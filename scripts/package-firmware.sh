#!/usr/bin/env bash
set -euo pipefail
mkdir upload
cp .config "upload/Config-$RELEASE_TAG.txt"
[[ "$CONFIG_ONLY" != true ]] || exit 0

target="bin/targets/$WRT_TARGET/$WRT_SUBTARGET"
shopt -s nullglob
manifests=("$target"/*.manifest)
(( ${#manifests[@]} )) || { echo "::error::缺少固件清单"; exit 1; }
for manifest in "${manifests[@]}"; do
  awk -v mode=manifest -f "$(dirname "$0")/check-packages.awk" "$manifest"
done
kernel=$(awk '$1=="kernel" {print $3; exit}' "${manifests[@]}")
plugins=$(awk '/^luci-(app|theme)/ {print $1}' "${manifests[@]}" | sort -u | paste -sd ' ')
wifi=none
[[ "$WRT_CONFIG" != *-WIFI-YES ]] || wifi=WIFI-YES
images=()
for file in "$target"/*; do
  [[ -f "$file" ]] || continue
  base=${file##*/}
  case "$base" in
    *.buildinfo|*.json|sha256sums*|*.asc|*.sig) continue ;;
    *.manifest|*-preloader.bin|*-gpt.bin|*-kernel.bin) ;;
    *.bin|*.ubi|*.ubin|*.itb|*.img|*.img.gz|*.vmdk*|*.iso|*.tar|*.tar.gz|*.fit|*.trx|*.chk|*.sysupgrade) images+=("$base") ;;
  esac
  if [[ "$base" == *"$WRT_TARGET"*.* ]]; then
    base=$WRT_TARGET${base#*"$WRT_TARGET"}
    base="${base%%.*}-$WRT_INFO-$WRT_BRANCH-$wifi-$WRT_DATE.${base#*.}"
  fi
  [[ ! -e "upload/$base" ]] || { echo "::error::附件重名 $base"; exit 1; }
  mv "$file" "upload/$base"
done
(( ${#images[@]} )) || { echo "::error::没有固件镜像"; exit 1; }
# 镜像超出分区限制时 make 可能成功但跳过该设备。保留其它设备并标出缺项。
missing=()
while IFS= read -r device; do
  [[ "$WRT_TARGET" != x86 ]] || continue
  found=false
  for image in "${images[@]}"; do
    if [[ "$image" == *"-$device-"* || "$image" == *"-$device."* ]]; then
      found=true
      break
    fi
  done
  if [[ "$found" == false ]]; then
    echo "::warning::未找到 $device 对应的镜像，请检查编译日志"
    missing+=("$device")
  fi
done < <(sed -n 's/^CONFIG_TARGET_DEVICE_.*_DEVICE_\(.*\)=y$/\1/p' .config)
cp third-party-sources.txt upload/
cd upload
sha256sum -- * > SHA256SUMS.txt
cat > release-notes.txt <<EOF
KangWrt · $WRT_CONFIG

请按设备型号、硬件版本和分区布局选择镜像，刷机前核对 SHA256SUMS.txt。

- 源码 [$WRT_SOURCE · $WRT_BRANCH](${WRT_REPO%.git}/commit/$WRT_HASH)
- 平台 $WRT_TARGET / $WRT_SUBTARGET
- 内核 ${kernel:-未知}
- 管理地址 $WRT_IP，首次登录请设置密码
- 无线设备默认 SSID 前缀 $WRT_SSID，默认密钥 $WRT_WORD，请立即修改
- LuCI 插件（各机型可能不同） $plugins
EOF

if (( ${#missing[@]} )); then
  printf '\n**未匹配到镜像的设备** %s\n' "${missing[*]}" >> release-notes.txt
fi
