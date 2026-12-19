#!/usr/bin/env bash
# 清理已暂停的 swow-rc 轨在 GHCR 上的镜像/tag。
# 默认 DRY_RUN=true，只列出将要删除的 package version。
# 只删除「所有 tag 都属于 swow-rc 轨道」的 package version，混用 tag 的版本会跳过并告警。
#
# 注意：Aliyun ACR 不在此自动清理。ACR_TOKEN 换出的 Bearer token 只有 pull/push 权限
# （DELETE manifest 返回 401 Action delete）；按当前决策保留 ACR 上的 swow-rc 历史 tag，
# 需要时在阿里云 ACR 控制台手动删除。
set -Eeuo pipefail

dry_run="${DRY_RUN:-true}"
owner="${OWNER:-era-cloud}"
package="${PACKAGE:-php}"
tag_re='swow-(2(\.0)?-)?rc($|-)'

echo "mode=$([ "$dry_run" = "true" ] && echo dry-run || echo delete)"

gh api --paginate "/orgs/$owner/packages/container/$package/versions?per_page=100" > /tmp/ghcr-versions.json

jq -r --arg re "$tag_re" '
  .[]
  | select((.metadata.container.tags // []) as $tags
      | ($tags | length) > 0
      and all($tags[]; test($re)))
  | [.id, ((.metadata.container.tags // []) | join(","))] | @tsv
' /tmp/ghcr-versions.json > /tmp/ghcr-swow-rc.tsv

ghcr_count="$(wc -l < /tmp/ghcr-swow-rc.tsv | tr -d ' ')"
ghcr_tags="$(jq -r --arg re "$tag_re" '[.[] | select((.metadata.container.tags // []) as $tags | ($tags | length) > 0 and all($tags[]; test($re))) | (.metadata.container.tags // [])[]] | length' /tmp/ghcr-versions.json)"
echo "GHCR candidates: $ghcr_count package versions / $ghcr_tags tags"
cut -f1,2 /tmp/ghcr-swow-rc.tsv | head -80

# 检查是否有「部分 tag 属于 swow-rc」的版本（不自动删除）
mixed="$(jq -r --arg re "$tag_re" '
  .[]
  | select((.metadata.container.tags // []) as $tags
      | ($tags | length) > 0
      and any($tags[]; test($re))
      and (all($tags[]; test($re)) | not))
  | [.id, ((.metadata.container.tags // []) | join(","))] | @tsv
' /tmp/ghcr-versions.json)"
if [ -n "$mixed" ]; then
	echo "::warning::存在混用 tag 的 GHCR package version，已跳过："
	echo "$mixed"
fi

ghcr_fail=0
if [ "$dry_run" != "true" ]; then
	while IFS=$'\t' read -r id tags; do
		[ -n "$id" ] || continue
		if gh api -X DELETE "/orgs/$owner/packages/container/$package/versions/$id" > /dev/null; then
			echo "GHCR deleted $id ($tags)"
		else
			echo "::warning::GHCR delete failed $id ($tags)"
			ghcr_fail=$((ghcr_fail + 1))
		fi
	done < /tmp/ghcr-swow-rc.tsv
	sleep 5
	gh api --paginate "/orgs/$owner/packages/container/$package/versions?per_page=100" > /tmp/ghcr-after.json
	left="$(jq -r --arg re "$tag_re" '[.[] | (.metadata.container.tags // [])[] | select(test($re))] | length' /tmp/ghcr-after.json)"
	echo "remaining GHCR swow-rc tags: $left"
fi

echo "=== summary ==="
echo "dry_run=$dry_run ghcr_versions=$ghcr_count ghcr_tags=$ghcr_tags ghcr_fail=$ghcr_fail"
if [ "$ghcr_fail" -gt 0 ]; then
	exit 1
fi
