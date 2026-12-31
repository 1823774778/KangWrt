#!/usr/bin/env bash
# 本地离线回归测试。使用临时目录和模拟 GitHub CLI，不连接发布仓库。
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
export WRT_INFO=VIKINGYFY WRT_BRANCH=owrt WRT_SOURCE=VIKINGYFY/immortalwrt
export WRT_REPO=https://github.com/VIKINGYFY/immortalwrt.git WRT_HASH=abc123
export WRT_IP=192.168.10.1 WRT_SSID=KangWrt WRT_WORD=12345678
export WRT_DATE=26.12.30-04.45.52 CONFIG_ONLY=false
export WRT_CONFIG WRT_TARGET WRT_SUBTARGET RELEASE_TAG
export WITH_ZWMESH=false
cd "$tmp"
for profile in "$root"/configs/*.config; do
  WRT_CONFIG=$(basename "$profile" .config)
  [[ "$WRT_CONFIG" != General ]] || continue
  WRT_TARGET=$(sed -n 's/^CONFIG_TARGET_\([^_=]*\)=y$/\1/p' "$profile" | head -1)
  WRT_SUBTARGET=$(sed -n "s/^CONFIG_TARGET_${WRT_TARGET}_\\([^_=]*\\)=y$/\\1/p" "$profile" | head -1)
  RELEASE_TAG="$WRT_CONFIG-$WRT_INFO-$WRT_BRANCH-$WRT_DATE"
  echo "$RELEASE_TAG" >> tags
  echo "${RELEASE_TAG%.*}.01" >> tags
  (
    mkdir "$WRT_CONFIG"
    cd "$WRT_CONFIG"
    cat "$profile" > .config
    if [[ "$WRT_CONFIG" != IPQ50XX ]]; then cat "$root/configs/General.config" >> .config; fi
    echo CONFIG_PACKAGE_luci-theme-maofan=y >> .config
    if [[ "$WRT_CONFIG" == IPQ50XX ]]; then
      for pkg in luci-app-samba4 samba4-server luci-app-wolultra luci-app-gecoosac gecoosac; do
        if printf '%s\n' "CONFIG_PACKAGE_$pkg=y" | awk -v mode=config -f "$root/scripts/check-packages.awk" .config - > result; then exit 1; fi
        grep -Fq "$pkg" result
      done
    fi
    bash "$root/scripts/check-config.sh" "$profile" .config
    if bash "$root/scripts/check-config.sh" "$profile" /dev/null >/dev/null; then exit 1; fi
    target=bin/targets/$WRT_TARGET/$WRT_SUBTARGET
    mkdir -p "$target/packages"
    touch third-party-sources.txt "$target/profiles.json" "$target/packages/test.apk"
    prefix="$target/immortalwrt-$WRT_TARGET-$WRT_SUBTARGET"
    printf 'kernel - 6.18.1\nluci-app-lucky - 1\n' > "$prefix.manifest"
    sed -n 's/^CONFIG_PACKAGE_\([^=]*\)=y$/\1 - 1/p' .config >> "$prefix.manifest"
    cp "$prefix.manifest" "$prefix-extra.manifest"
    if [[ "$WRT_CONFIG" == IPQ50XX ]]; then
      sed 's/^CONFIG_PACKAGE_iw=y$/CONFIG_PACKAGE_iw=m/' .config > module.config
      if bash "$root/scripts/check-config.sh" "$profile" module.config > result; then exit 1; fi
      grep -qw iw result
      sed -i '/^kmod-nft-netdev -/d; /^tc-tiny -/d' "$prefix-extra.manifest"
      if bash "$root/scripts/package-firmware.sh" > result; then exit 1; fi
      grep -q 'kmod-nft-netdev.*tc-tiny' result
      rm "upload/Config-$RELEASE_TAG.txt"
      rmdir upload
      cp "$prefix.manifest" "$prefix-extra.manifest"
    fi
    case "$WRT_TARGET" in
      x86) ext=combined-efi.img.gz; touch "$prefix-combined.vmdk" ;;
      rockchip) ext=sysupgrade.img.gz ;;
      mediatek) ext=sysupgrade.itb; touch "$prefix-bl31-uboot.fip" "$prefix-preloader.bin" ;;
      airoha) ext=factory.ubi ;;
      *) ext=sysupgrade.bin ;;
    esac
    if grep -q '^CONFIG_TARGET_DEVICE_' .config; then
      while IFS= read -r device; do
        echo firmware > "$prefix-$device-$ext"
      done < <(sed -n 's/^CONFIG_TARGET_DEVICE_.*_DEVICE_\(.*\)=y$/\1/p' .config)
    else
      echo firmware > "$prefix-$ext"
    fi
    bash "$root/scripts/package-firmware.sh"
    cd upload
    sha256sum -c SHA256SUMS.txt >/dev/null
    [[ -f "Config-$RELEASE_TAG.txt" && ! -e profiles.json && ! -e packages ]]
    [[ $(grep -c '\.manifest$' SHA256SUMS.txt) == 2 ]]
    if grep -q '未匹配' release-notes.txt; then exit 1; fi
    grep -q "$WRT_TARGET-$WRT_SUBTARGET-.*${ext%%.*}-.*\.${ext#*.}$" SHA256SUMS.txt
    [[ "$WRT_TARGET" != mediatek ]] || grep -q '\.fip$' SHA256SUMS.txt
    [[ "$WRT_TARGET" != x86 ]] || grep -q '\.vmdk$' SHA256SUMS.txt
    echo "OK $RELEASE_TAG"
  )
done
printf '%s\n' other X86-VIKINGYFY-owrt-invalid KangWrt-MediaTek-2026-01-01_00-00-00 KangWrt-MediaTek-2026-01-02_00-00-00 >> tags
bash "$root/scripts/old-releases.sh" < tags > old
[[ $(wc -l < old) == 11 ]]
[[ $(grep -c '\.01$' old) == 10 ]]
grep -qx 'KangWrt-MediaTek-2026-01-01_00-00-00' old
mkdir check-only
cd check-only
touch .config
CONFIG_ONLY=true bash "$root/scripts/package-firmware.sh"
[[ -f "upload/Config-$RELEASE_TAG.txt" ]]
cd "$tmp/X86/upload"
export GITHUB_REPOSITORY=test/local GITHUB_SHA=123
RELEASE_TAG="X86-VIKINGYFY-owrt-$WRT_DATE"
export CLEAN_BEFORE_PUBLISH=false
# 模拟草稿创建、上传和 SHA256 确认。
gh() {
  case "$*" in
    'api --paginate '*'/assets?'*) if [[ -f ../assets ]]; then cat ../assets; fi ;;
    'api --paginate '*'.tag_name')
      [[ -s ../assets && ! -e ../published ]] || exit 1
      cat ../../tags ;;
    'api --paginate '*) echo '[]' ;;
    'release delete '*)
      echo "$3" >> ../deleted
      [[ "$3" != *'.52' ]] ;;
    'api -X PATCH '*) touch ../published ;;
    'api repos/test/local/releases/1 '*) printf '%s\ttrue\n' "$RELEASE_TAG" ;;
    'api repos/test/local/releases '*) echo 1 ;;
    'release upload '*)
      shift 3
      for asset in "$@"; do
        digest=$(sha256sum "$asset")
        printf '%s\tuploaded\tsha256:%s\n' "$asset" "${digest%% *}" >> ../assets
      done ;;
    *) exit 1 ;;
  esac
}
jq() { cat >/dev/null; }
export -f gh jq
bash "$root/scripts/release.sh"
[[ -f ../published && ! -e ../deleted ]]
rm ../published
echo notes > release-notes.txt
RELEASE_TAG=X86-VIKINGYFY-owrt-26.12.31-00.00.00
echo "$RELEASE_TAG" >> "$tmp/tags"
echo X86-VIKINGYFY-owrt-26.12.31-00.00.01 >> "$tmp/tags"
CLEAN_BEFORE_PUBLISH=true bash "$root/scripts/release.sh"
[[ -f ../published && $(wc -l < ../deleted) == 2 ]]
grep -Fxq X86-VIKINGYFY-owrt-26.12.30-04.45.52 ../deleted
grep -Fxq X86-VIKINGYFY-owrt-26.12.30-04.45.01 ../deleted
echo 'OK release and retention'
