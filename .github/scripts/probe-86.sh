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
enabled86="$(jq -r '.["8.6"].variants // [] | map(split("/")[1]) | unique | join(" / ")' versions.json 2>/dev/null || echo '?')"
enabled86_lines="$(jq -r '.["8.6"].variants // [] | map(split("/")[1])[]' versions.json 2>/dev/null || true)"
notify=""
for ext in $ready; do
	if ! grep -qx "$ext" <<< "$enabled86_lines"; then
		notify="$notify $ext"
	fi
done
notify="$(echo $notify)"
{
	echo
	echo "**本次探测就绪**：\`${ready:-无}\`"
	echo "- **8.6 当前已开放变体**：\`${enabled86}\`"
	echo "- **已就绪但 8.6 尚未启用**：\`${notify:-无}\`"
	echo
	echo "## 待处理 / 后续动作"
	echo
	echo "- 当前 8.6 已开放：\`$enabled86\`（base 为 cli/zts；扩展为 swow；swow-rc 仅在与 stable 不同源时生成）。"
	echo "- 待续：swoole/swoole 仍未适配 PHP 8.6（#6576 已关闭：维护者表示有计划但目前优先级不高）；就绪后可同时放开 8.6 的 \`swoole\` 与 \`thread\`（thread 依赖 zts base）。"
	echo "- swow stable 已升到 v2.2.0（PHP 8.6 所需）；后续跨大版本升级仍由 extensions.sh 保护、需人工确认。"
	echo "- 上游跟踪：swoole/swoole#6576（Support PHP 8.6）；swow/swow#295（Fix PHP 8.6 compatibility）、swow v2.2.0 发布说明（支持 PHP 8.6 \`Io\\Poll\`）。"
} >> "$STATUS_FILE"

echo "ready=$ready" >> "${GITHUB_OUTPUT:-/dev/null}"
echo "notify=$notify" >> "${GITHUB_OUTPUT:-/dev/null}"
echo "ready=$ready"
echo "notify=$notify"
