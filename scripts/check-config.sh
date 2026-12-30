#!/usr/bin/env bash
set -euo pipefail
profile=$1
config=$2
# defconfig 会静默丢掉当前源码不支持的设备。
while IFS= read -r option; do
  grep -Fxq "$option" "$config" || { echo "::error::未生效 $option"; exit 1; }
done < <(grep -E '^CONFIG_TARGET_([^=]+)=y$' "$profile")
grep -Fxq CONFIG_TARGET_MULTI_PROFILE=y "$config"
grep -Fxq CONFIG_TARGET_PER_DEVICE_ROOTFS=y "$config"
if [[ ${WITH_ZWMESH:-} == true ]]; then
  grep -Fxq CONFIG_PACKAGE_luci-app-wifiroam=y "$config"
fi
if [[ "$WRT_CONFIG" != IPQ50XX ]]; then
  for option in PACKAGE_luci-app-lucky PACKAGE_luci-theme-maofan PACKAGE_openssh-sftp-server DROPBEAR_SFTPSERVER; do
    grep -Fxq "CONFIG_$option=y" "$config" || { echo "::error::未生效 $option"; exit 1; }
  done
fi
