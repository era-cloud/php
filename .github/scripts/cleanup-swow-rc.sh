#!/usr/bin/env bash
# 清理已暂停的 swow-rc 轨在 GHCR 与 Aliyun ACR 上的镜像/tag。
# 默认 DRY_RUN=true，只列出将要删除的 package version / manifest digest。
# 只删除「所有 tag 都属于 swow-rc 轨道」的 GHCR package version，以及 ACR 上的 swow-rc tag。
set -Eeuo pipefail

dry_run="${DRY_RUN:-true}"
owner="${OWNER:-era-cloud}"
package="${PACKAGE:-php}"
repo="${ACR_REPO:-eracloud/php}"
tag_re='swow-(2(\.0)?-)?rc($|-)'

echo "mode=$([ "$dry_run" = "true" ] && echo dry-run || echo delete)"

# ---------- GHCR ----------
echo "=== GHCR package versions ==="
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
fi

# ---------- Aliyun ACR ----------
echo "=== Aliyun ACR tags ==="
if [ -z "${ACR_REGISTRY:-}" ] || [ -z "${ACR_USERNAME:-}" ] || [ -z "${ACR_TOKEN:-}" ]; then
	echo "::error::ACR_REGISTRY / ACR_USERNAME / ACR_TOKEN 未配置"
	exit 1
fi
auth="$(printf '%s:%s' "$ACR_USERNAME" "$ACR_TOKEN" | base64 | tr -d '\n')"
acr_base="https://$ACR_REGISTRY/v2/$repo"
acr_auth_header="Basic $auth"
# ACR 通常返回 Bearer challenge（realm/service），用账号密码换取 token 后再调用 registry API
probe_hdr="$(mktemp)"
curl -sS -D "$probe_hdr" -o /dev/null "https://$ACR_REGISTRY/v2/" || true
www_auth="$(tr -d '\r' < "$probe_hdr" | awk 'tolower($1)=="www-authenticate:" { $1=""; sub(/^ /, ""); print }' | tail -1)"
rm -f "$probe_hdr"
if [[ "$www_auth" =~ ^[Bb]earer ]]; then
	realm="$(sed -n 's/.*realm="\([^"]*\)".*/\1/p' <<<"$www_auth")"
	service="$(sed -n 's/.*service="\([^"]*\)".*/\1/p' <<<"$www_auth")"
	echo "ACR auth: Bearer token exchange (realm=$realm service=$service)"
	token_args=(--data-urlencode "scope=repository:$repo:pull,push,delete")
	[ -n "$service" ] && token_args+=(--data-urlencode "service=$service")
	token_json="$(curl -fsS -u "$ACR_USERNAME:$ACR_TOKEN" -G "$realm" "${token_args[@]}")"
	acr_token="$(jq -r '.token // .access_token // empty' <<<"$token_json")"
	if [ -z "$acr_token" ]; then
		echo "::error::ACR token exchange returned no token"
		exit 1
	fi
	acr_auth_header="Bearer $acr_token"
	if [ "${DEBUG_AUTH:-}" = "true" ]; then
		python3 -c 'import sys,base64; p=sys.argv[1].split(".")[1]; p+="="*(-len(p)%4); print(base64.urlsafe_b64decode(p).decode())' "$acr_token"
		exit 0
	fi
else
	echo "ACR auth: Basic"
fi
acr_tags="/tmp/acr-tags.txt"
: > "$acr_tags"
url="$acr_base/tags/list?n=1000"
while [ -n "$url" ]; do
	hdr="$(mktemp)"
	body="$(mktemp)"
	curl -fsS -D "$hdr" -H "Authorization: $acr_auth_header" "$url" -o "$body"
	jq -r '.tags[]?' "$body" >> "$acr_tags"
	next="$(tr -d '\r' < "$hdr" | awk 'tolower($1)=="link:" { print $0 }' | sed -n 's/.*<\([^>]*\)>; rel="next".*/\1/p' | head -1)"
	rm -f "$hdr" "$body"
	if [ -z "$next" ]; then
		url=""
	elif [[ "$next" == http* ]]; then
		url="$next"
	elif [[ "$next" == /* ]]; then
		url="https://$ACR_REGISTRY$next"
	else
		url="https://$ACR_REGISTRY/$next"
	fi
done
echo "ACR total tags: $(wc -l < "$acr_tags" | tr -d ' ')"
grep -E "$tag_re" "$acr_tags" | sort -u > /tmp/acr-swow-rc-tags.txt || true
acr_tag_count="$(wc -l < /tmp/acr-swow-rc-tags.txt | tr -d ' ')"
echo "ACR swow-rc tag candidates: $acr_tag_count"
head -80 /tmp/acr-swow-rc-tags.txt

# 按 manifest digest 分组（多个别名 tag 可能指向同一 digest）
: > /tmp/acr-digests.tsv
while IFS= read -r tag; do
	[ -n "$tag" ] || continue
	hdr="$(mktemp)"
	if ! curl -fsS -D "$hdr" -o /dev/null \
		-H "Authorization: $acr_auth_header" \
		-H 'Accept: application/vnd.oci.image.index.v1+json, application/vnd.docker.distribution.manifest.list.v2+json, application/vnd.oci.image.manifest.v1+json, application/vnd.docker.distribution.manifest.v2+json' \
		"$acr_base/manifests/$tag"; then
		echo "::warning::ACR manifest resolve failed: $tag"
		rm -f "$hdr"
		continue
	fi
	digest="$(tr -d '\r' < "$hdr" | awk 'tolower($1)=="docker-content-digest:" { print $2 }' | tail -1)"
	rm -f "$hdr"
	if [ -z "$digest" ]; then
		echo "::warning::ACR digest missing: $tag"
		continue
	fi
	printf '%s\t%s\n' "$digest" "$tag" >> /tmp/acr-digests.tsv
done < /tmp/acr-swow-rc-tags.txt

cut -f1 /tmp/acr-digests.tsv | sort -u > /tmp/acr-unique-digests.txt
acr_digest_count="$(wc -l < /tmp/acr-unique-digests.txt | tr -d ' ')"
echo "ACR unique manifest digests: $acr_digest_count"
awk -F'\t' '{a[$1]=a[$1] (a[$1]?",":"") $2} END{for(d in a) print d"\t"a[d]}' /tmp/acr-digests.tsv | sort | head -80

acr_fail=0
if [ "$dry_run" != "true" ]; then
	while IFS= read -r digest; do
		[ -n "$digest" ] || continue
		code="$(curl -sS -o /tmp/acr-delete.out -w '%{http_code}' -X DELETE \
			-H "Authorization: $acr_auth_header" "$acr_base/manifests/$digest")"
		case "$code" in
		200|202|204)
			echo "ACR deleted $digest"
			;;
		404)
			echo "ACR already absent $digest"
			;;
		*)
			echo "::warning::ACR delete failed $digest HTTP $code: $(head -c 300 /tmp/acr-delete.out)"
			acr_fail=$((acr_fail + 1))
			;;
		esac
	done < /tmp/acr-unique-digests.txt
fi

echo "=== summary ==="
echo "dry_run=$dry_run ghcr_versions=$ghcr_count ghcr_tags=$ghcr_tags acr_tags=$acr_tag_count acr_digests=$acr_digest_count ghcr_fail=$ghcr_fail acr_fail=$acr_fail"
if [ "$dry_run" != "true" ]; then
	sleep 5
	gh api --paginate "/orgs/$owner/packages/container/$package/versions?per_page=100" > /tmp/ghcr-after.json
	left_ghcr="$(jq -r --arg re "$tag_re" '[.[] | (.metadata.container.tags // [])[] | select(test($re))] | length' /tmp/ghcr-after.json)"
	: > "$acr_tags"
	url="$acr_base/tags/list?n=1000"
	while [ -n "$url" ]; do
		hdr="$(mktemp)"
		body="$(mktemp)"
		curl -fsS -D "$hdr" -H "Authorization: $acr_auth_header" "$url" -o "$body"
		jq -r '.tags[]?' "$body" >> "$acr_tags"
		next="$(tr -d '\r' < "$hdr" | awk 'tolower($1)=="link:" { print $0 }' | sed -n 's/.*<\([^>]*\)>; rel="next".*/\1/p' | head -1)"
		rm -f "$hdr" "$body"
		if [ -z "$next" ]; then url=""; elif [[ "$next" == http* ]]; then url="$next"; elif [[ "$next" == /* ]]; then url="https://$ACR_REGISTRY$next"; else url="https://$ACR_REGISTRY/$next"; fi
	done
	left_acr="$(grep -cE "$tag_re" "$acr_tags" || true)"
	echo "remaining swow-rc tags: ghcr=$left_ghcr acr=$left_acr"
fi
if [ "$ghcr_fail" -gt 0 ] || [ "$acr_fail" -gt 0 ]; then
	exit 1
fi
