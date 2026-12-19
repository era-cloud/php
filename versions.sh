#!/usr/bin/env bash
set -Eeuo pipefail
cd "$(dirname "$(readlink -f "$BASH_SOURCE")")"

# TODO consume https://www.php.net/releases/branches.php and https://www.php.net/pre-release-builds.php?format=json here like in Go, Julia, etc (so we can have a canonical "here's all the versions possible" mode, and more automated metadata like EOL 👀)

versions=( "$@" )
if [ ${#versions[@]} -eq 0 ]; then
	# 只认 8.x 版本目录；用 */ 会把 docs/ 之类也当成 PHP 版本
	shopt -s nullglob
	versions=( 8.*/ )
	shopt -u nullglob
	json='{}'
else
	json="$(< versions.json)"
fi
versions=( "${versions[@]%/}" )

now="$(date --utc '+%s')"

for version in "${versions[@]}"; do
	rcVersion="${version%-rc}"
	export version rcVersion
	export has_swoole_rc="$(jq -r 'if .["swoole/swoole"].rc != null then "1" else "0" end' extensions.json)"
	# swow-rc 仅在 rc.ref 与 stable.ref 不同（真正不同的 pre-release HEAD）时生成；
	# 同源时暂停，避免与 stable 产出重复镜像/滞后的 alpha 版本号。
	export has_swow_rc="$(jq -r '
		if .["swow/swow-extension"].rc != null
			and (.["swow/swow-extension"].rc.ref // "") != (.["swow/swow-extension"].stable.ref // "")
		then "1" else "0" end
	' extensions.json)"

	# scrape the relevant API based on whether we're looking for pre-releases
	if [ "$rcVersion" = "$version" ]; then
		apiUrl="https://www.php.net/releases/index.php?json&max=100&version=${rcVersion%%.*}"
		apiJqExpr='
			(keys[] | select(startswith(env.rcVersion))) as $version
			| [ $version, (
				.[$version].source[]
				| select(.filename | endswith(".xz"))
				|
					"https://www.php.net/distributions/" + .filename,
					"https://www.php.net/distributions/" + .filename + ".asc",
					.sha256 // ""
			) ]
		'
	else
		apiUrl='https://www.php.net/pre-release-builds.php?format=json'
		apiJqExpr='
			(.releases // [])[]
			| select(.version | startswith(env.rcVersion))
			| [
				.version,
				.files.xz.path // "",
				"",
				.files.xz.sha256 // ""
			]
		'
	fi
	apiUrl+="&cachebuster=$now" # combat over-aggressive cache on php.net
	IFS=$'\n'
	possibles=( $(
		curl -fsSL --retry 5 --retry-delay 5 --retry-all-errors "$apiUrl" \
			| jq --raw-output "$apiJqExpr | @sh" \
			| sort -rV
	) )
	unset IFS

	if [ "${#possibles[@]}" -eq 0 ]; then
		echo >&2 "warning: skipping/removing '$version' (does not appear to exist upstream)"
		json="$(jq <<<"$json" -c '.[env.version] = null')"
		continue
	fi

	# format of "possibles" array entries is "VERSION URL.TAR.XZ URL.TAR.XZ.ASC SHA256" (each value shell quoted)
	#   see the "apiJqExpr" values above for more details
	eval "possi=( ${possibles[0]} )"
	fullVersion="${possi[0]}"
	url="${possi[1]}"
	ascUrl="${possi[2]}"
	sha256="${possi[3]}"

	if ! curl --head -fsSL --retry 5 --retry-delay 5 --retry-all-errors "$url" -o /dev/null; then
		echo >&2 "error: '$url' appears to be missing"
		exit 1
	fi

	# if we don't have a .asc URL, let's just assume one :)
	if [ -z "$ascUrl" ]; then
		ascUrl="$url.asc"
	fi

	echo "$version: $fullVersion"
	if ! grep -q "^$version=" .env.current.version; then
		echo "$version=$fullVersion" >> .env.current.version
	else
		if [ "$(uname)" == 'Darwin' ]; then
			# Mac OS X 操作系统
			sed -i '' "s/\($version=[^ ]*\)/$version=$fullVersion/" .env.current.version
		else
			# GNU/Linux操作系统
			sed -i "s/\($version=[^ ]*\)/$version=$fullVersion/" .env.current.version
		fi
	fi
	export fullVersion url ascUrl sha256
	json="$(
		jq <<<"$json" -c '
			.[env.version] = {
				version: env.fullVersion,
				url: env.url,
				ascUrl: env.ascUrl,
				sha256: env.sha256,
				variants: [
					# order here controls the order of the library/ file
					(
						"trixie",
						"bookworm",
						"alpine3.25",
						"alpine3.24",
						empty
					) as $suite
					| (
						"cli",
						# 8.6+：swow 已适配（v2.2.0），开放 swow（swow-rc 仅在 rc/stable 不同源时生成）；
						# swoole / thread 尚无支持 8.6 的版本（swoole 源码里 #error require PHP <= 8.5）。
						# 扩展 RC 轨按 extensions.json 里是否存在 rc 决定是否生成。
						(if env.rcVersion | IN("8.2", "8.3", "8.4", "8.5") then
							"zts", "swoole", "swow", "thread",
							(if env.has_swoole_rc == "1" then "swoole-rc" else empty end),
							(if env.has_swow_rc == "1" then "swow-rc" else empty end)
						 else
							"zts", "swow",
							(if env.has_swow_rc == "1" then "swow-rc" else empty end)
						 end),
						empty
					) as $variant
					| "\($suite)/\($variant)"
				],
			}
		'
	)"

	# make sure RCs and releases have corresponding pairs
	json="$(jq <<<"$json" -c '
		.[
			env.version
			+ if env.version == env.rcVersion then
				"-rc"
			else "" end
		] //= null
	')"
done

jq <<<"$json" 'to_entries | sort_by(.key) | from_entries' > versions.json
