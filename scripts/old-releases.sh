#!/usr/bin/env bash
# 仅输出已知平台中可以清理的旧标签。固定宽度时间串可按字典序比较。
set -euo pipefail
export LC_ALL=C
platforms='X86|ROCKCHIP|MEDIATEK-WIFI-YES|IPQ95XX|IPQ807X-WIFI-YES|IPQ60XX-WIFI-YES|IPQ53XX|AIROHA-AN7581|AIROHA-AN7583|IPQ50XX'
current="^($platforms)-VIKINGYFY-owrt-[0-9]{2}\.[0-9]{2}\.[0-9]{2}-[0-9]{2}\.[0-9]{2}\.[0-9]{2}$"
legacy='^(KangWrt-(Qualcomm(-IPQ60xx|-IPQ807x)?|MediaTek))-[0-9]{4}-[0-9]{2}-[0-9]{2}_[0-9]{2}-[0-9]{2}-[0-9]{2}$'
# 自动发布只清理同平台、早于本次草稿的所有正式版。无参数时沿用手动保留规则。
if (( $# )); then
  [[ "$1" =~ $current ]] || exit 1
  platform=${BASH_REMATCH[1]}
  while IFS= read -r tag; do
    if [[ "$tag" =~ $current && "${BASH_REMATCH[1]}" == "$platform" && "$tag" < "$1" ]]; then
      echo "$tag"
    fi
  done
  exit 0
fi
declare -A kept=()
while IFS= read -r tag; do
  if [[ "$tag" =~ $current || "$tag" =~ $legacy ]]; then
    group=${BASH_REMATCH[1]}
    if [[ -n ${kept[$group]:-} ]]; then
      echo "$tag"
    else
      kept[$group]=1
    fi
  fi
done < <(sort -ru)
