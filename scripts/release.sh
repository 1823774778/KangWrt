#!/usr/bin/env bash
# SPDX-License-Identifier: MIT
# Copyright (C) 2026 VIKINGYFY
set -euo pipefail
RELEASE_BODY=$(cat release-notes.txt)
rm release-notes.txt
sha256sum --check SHA256SUMS.txt
declare -A expected
for file in *; do
  checksum=$(sha256sum -- "$file")
  expected["$file"]="sha256:${checksum%% *}"
done

releases="repos/$GITHUB_REPOSITORY/releases"
clean_before_publish=${CLEAN_BEFORE_PUBLISH:-false}
cleanup_platform() {
  local old_tags old_tag
  old_tags=$(gh api --paginate "$releases?per_page=100" \
    --jq '.[] | select(.draft == false and .prerelease == false) | .tag_name' |
    bash "$(dirname "${BASH_SOURCE[0]}")/old-releases.sh" "$RELEASE_TAG") || {
      echo "::warning::无法获取旧固件列表，继续发布 $RELEASE_TAG"
      return 0
    }
  while IFS= read -r old_tag; do
    [[ -n "$old_tag" ]] || continue
    echo "清理旧固件 $old_tag"
    gh release delete "$old_tag" --repo "$GITHUB_REPOSITORY" --yes --cleanup-tag ||
      echo "::warning::清理失败 $old_tag，继续发布 $RELEASE_TAG"
  done <<< "$old_tags"
}

id=
max_attempts=4
# 上传可能已完成但响应丢失，最后一轮只核对附件，不再上传。
for (( attempt=0; attempt<=max_attempts; attempt++ )); do
  if (( attempt )); then sleep "$((1 << attempt))"; fi
  if [[ -z "$id" ]]; then
    match=$(gh api --paginate "$releases?per_page=100" |
      jq -r --arg tag "$RELEASE_TAG" '.[] | select(.tag_name == $tag) | .id') || continue
    if [[ -z "$match" ]]; then
      (( attempt < max_attempts )) || break
      match=$(gh api "$releases" -f tag_name="$RELEASE_TAG" -f name="$RELEASE_TAG" \
        -f body="$RELEASE_BODY" -f target_commitish="$GITHUB_SHA" -F draft=true --jq '.id') || continue
    fi
    [[ "$match" =~ ^[0-9]+$ ]] || exit 1
    id=$match
  fi

  info=$(gh api "$releases/$id" --jq '[.tag_name, .draft] | @tsv') || continue
  IFS=$'\t' read -r tag draft <<< "$info"
  [[ "$tag" == "$RELEASE_TAG" ]] || exit 1
  assets=$(gh api --paginate "$releases/$id/assets?per_page=100" \
    --jq '.[] | [.name, .state, .digest] | @tsv') || continue
  declare -A remote=()
  while IFS=$'\t' read -r name state digest; do
    [[ -n "$name" ]] && remote["$name"]="$state:$digest"
  done <<< "$assets"
  missing=() replace=()
  for file in "${!expected[@]}"; do
    [[ ${remote[$file]:-} == "uploaded:${expected[$file]}" ]] && continue
    if [[ -v "remote[$file]" ]]; then replace+=("$file"); else missing+=("$file"); fi
  done

  if (( ${#missing[@]} + ${#replace[@]} == 0 )); then
    echo "已验证 ${#expected[@]} 个发布文件的 SHA256"
    [[ "$draft" == false ]] && exit 0
    if [[ "$draft" == true && "$clean_before_publish" == true ]]; then
      cleanup_platform
      clean_before_publish=false
    fi
    gh api -X PATCH "$releases/$id" -F draft=false --jq '.html_url' && exit 0
    continue
  fi
  [[ "$draft" == true && "$attempt" -lt "$max_attempts" ]] || break
  echo "第 $((attempt + 1)) 轮，待上传 ${#missing[@]} 个文件，待替换 ${#replace[@]} 个文件"
  if (( ${#missing[@]} )); then gh release upload "$RELEASE_TAG" "${missing[@]}" || continue; fi
  if (( ${#replace[@]} )); then gh release upload "$RELEASE_TAG" --clobber "${replace[@]}" || continue; fi
done
echo "::error::发布失败 $RELEASE_TAG"
exit 1
