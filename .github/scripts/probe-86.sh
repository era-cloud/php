#!/usr/bin/env bash
# 探测 swoole / swow 上游主干能否在 PHP 8.6 的 base 镜像上编译并加载。
#
# 用法：
#   IMAGE=ghcr.io/era-cloud/php:8.6-cli-trixie STATUS_FILE=/tmp/probe-86.md ./probe-86.sh
#
# 退出码总是 0（探测结果通过 GITHUB_OUTPUT 的 ready 与 STATUS_FILE 汇报）。
set -Eeuo pipefail

IMAGE="${IMAGE:-ghcr.io/era-cloud/php:8.6-cli-trixie}"
STATUS_FILE="${STATUS_FILE:-/tmp/probe-86-status.md}"

SWOOLE_DEPS='autoconf libbrotli-dev libc-ares-dev libcurl4-openssl-dev liblz4-dev libpq-dev libsqlite3-dev libssl-dev libxml2-dev libzstd-dev pkgconf'
SWOW_DEPS='libbz2-dev libc-ares-dev libcurl4-openssl-dev libffi-dev libicu-dev libpcre2-dev libpng-dev libpq-dev libssl-dev libtidy-dev libxml2-dev libzip-dev pkgconf'

ready=""
rows_file="/tmp/probe-86-rows.md"
details_file="/tmp/probe-86-details.md"
: > "$rows_file"
: > "$details_file"
{
	echo "# PHP 8.6 扩展适配进度（swoole / swow）"
	echo
	echo "> 本 issue 由 \`.github/workflows/check-86-extensions.yml\` 自动更新（探测脚本 \`.github/scripts/probe-86.sh\`）。"
	echo
	echo "- 探测镜像：\`$IMAGE\`"
	echo "- 探测时间：$(date -u '+%Y-%m-%dT%H:%M:%SZ')"
	echo
	echo "## 编译探测结果"
	echo
	echo "| 扩展 | 上游分支 | HEAD | 结果 |"
	echo "| --- | --- | --- | --- |"
} > "$STATUS_FILE"

probe() { # <name> <repo> <branch> <deps> [configure args...]
	local name="$1" repo="$2" branch="$3" deps="$4"; shift 4
	local cfg="$*"
	local log="/tmp/probe-$name.log"
	local errfile="/tmp/probe-$name-err.txt"
	local ok=0
	: > "$errfile"

	if docker run --rm --name "ws-probe-$name" \
		-e NAME="$name" -e REPO="$repo" -e BRANCH="$branch" -e DEPS="$deps" -e CONFIG_ARGS="$cfg" \
		--entrypoint bash "$IMAGE" -euc '
		set -e
		export DEBIAN_FRONTEND=noninteractive
		apt-get update -qq
		apt-get install -y -qq --no-install-recommends git $DEPS > /tmp/apt.log 2>&1 || { tail -30 /tmp/apt.log; exit 1; }
		git clone -q --depth 1 --branch "$BRANCH" "https://github.com/$REPO.git" /tmp/src
		cd /tmp/src
		git log -1 --format="HEAD %h %cs %s" --date=short
		phpize > /tmp/phpize.log 2>&1 || { tail -30 /tmp/phpize.log; exit 1; }
		export CXXFLAGS="${CXXFLAGS:-} -fpermissive"
		if [ -n "$CONFIG_ARGS" ]; then
			read -r -a cfg <<< "$CONFIG_ARGS"
			./configure "${cfg[@]}" > /tmp/configure.log 2>&1 || { tail -40 /tmp/configure.log; exit 1; }
		else
			./configure > /tmp/configure.log 2>&1 || { tail -40 /tmp/configure.log; exit 1; }
		fi
		make -j"$(nproc)" > /tmp/make.log 2>&1 || {
			grep -E "#error|error:|Error|undefined reference" /tmp/make.log | sed -E "s/^([0-9]+:)+//" | awk "!seen[\$0]++" | head -30 || tail -40 /tmp/make.log
			exit 1
		}
		make install > /tmp/install.log 2>&1 || { tail -30 /tmp/install.log; exit 1; }
		php -d extension="$NAME.so" --ri "$NAME" > /tmp/verify.log 2>&1 \
			|| php -d extension="$NAME.so" -m | grep -qi "$NAME" \
			|| { tail -30 /tmp/verify.log; exit 1; }
		echo BUILD_AND_LOAD_OK
	' > "$log" 2>&1; then
		ok=1
		ready="$ready $name"
		echo "::notice title=$name::$repo@$branch 已可在 PHP 8.6 上编译并加载"
	else
		echo "::warning title=$name::$repo@$branch 仍无法在 PHP 8.6 上编译"
		grep -E '#error|error:|Error|fatal|FAILED|configure: error|undefined reference' "$log" \
			| sed -E 's/^([0-9]+:)+//' | awk '!seen[$0]++' | head -15 > "$errfile" || true
		if [ ! -s "$errfile" ]; then
			tail -20 "$log" > "$errfile" || true
		fi
		cat "$errfile"
	fi

	local head
	head="$(grep -m1 -E '^HEAD ' "$log" | sed 's/^HEAD //' || true)"
	if [ "$ok" = 1 ]; then
		echo "| $name | \`$repo@$branch\` | \`${head:-?}\` | ✅ 可编译并可加载 |" >> "$rows_file"
	else
		echo "| $name | \`$repo@$branch\` | \`${head:-?}\` | ❌ 仍失败 |" >> "$rows_file"
		{
			echo
			echo "### $name 失败摘录"
			echo
			echo '```'
			sed 's/^/  /' "$errfile" | head -20
			echo '```'
		} >> "$details_file"
	fi
}

probe swoole swoole/swoole master "$SWOOLE_DEPS" \
	--enable-swoole-curl --enable-cares --enable-brotli \
	--enable-swoole-pgsql --enable-swoole-sqlite --with-openssl-dir=/usr
probe swow swow/swow-extension develop "$SWOW_DEPS"

if [ -s "$rows_file" ]; then cat "$rows_file" >> "$STATUS_FILE"; fi
if [ -s "$details_file" ]; then cat "$details_file" >> "$STATUS_FILE"; fi
ready="$(echo $ready)"
{
	echo
	echo "**本次探测就绪**：\`${ready:-无}\`"
	echo
	echo "## 待处理 / 后续动作"
	echo
	echo "- 当前 fork 的 8.6 仍只生成 \`cli\` / \`zts\`（\`versions.sh\` 的 \`IN(\"8.2\", \"8.3\", \"8.4\", \"8.5\")\` 限制），需等扩展就绪后再放开。"
	echo "- \`swow\` 就绪：\`extensions.json\` 的 swow stable 仍 pin 在 **v1.6.2**（2025-11）；上游 v2.x 是跨大版本、\`extensions.sh\` 只 warning 不自动升。支持 PHP 8.6 的是 **v2.2.0**（2026-12-03），需人工确认是否把 8.2–8.5 的 swow 一起升到 v2，或为 8.6 单独 pin。"
	echo "- \`swoole\` 就绪：可同时放开 8.6 的 \`swoole\` 与 \`thread\`（thread 依赖 zts 变体）。"
	echo "- 上游跟踪：swoole/swoole#6576（Support PHP 8.6，已关闭：维护者表示有计划但目前优先级不高）；swow/swow#295（Fix PHP 8.6 compatibility）、swow v2.2.0 发布说明（支持 PHP 8.6 \`Io\\Poll\`）。"
} >> "$STATUS_FILE"

echo "ready=$ready" >> "${GITHUB_OUTPUT:-/dev/null}"
echo "ready=$ready"
