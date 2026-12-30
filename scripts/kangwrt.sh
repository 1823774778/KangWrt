#!/usr/bin/env bash
# KangWrt 固件定制脚本：在 OpenWrt 源码树的根目录下执行。
# 改写自 laipeng668/openwrt-ci-roc 的 Roc-script.sh
#（MIT License，Copyright (c) 2019-2020 P3TERX <https://p3terx.com>）。
set -Eeuo pipefail

trap 'echo "Error: KangWrt 定制脚本在第 $LINENO 行失败" >&2' ERR

WORKSPACE="${GITHUB_WORKSPACE:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
GIT_CLONE_RETRY_COUNT="${GIT_CLONE_RETRY_COUNT:-3}"
THIRD_PARTY_SOURCES_FILE="${THIRD_PARTY_SOURCES_FILE:-$PWD/third-party-sources.txt}"

# maofan 主题与仪表盘
MAOFAN_REPO="${MAOFAN_REPO:-https://github.com/huladabang/luci-theme-maofan.git}"
MAOFAN_BRANCH="${MAOFAN_BRANCH:-main}"
# eMMC 健康检测
EMMC_HEALTH_REPO="${EMMC_HEALTH_REPO:-https://github.com/adminchenyu/eMMC-Health.git}"
EMMC_HEALTH_BRANCH="${EMMC_HEALTH_BRANCH:-main}"
# Lucky：端口转发 / DDNS / 反向代理
LUCKY_REPO="${LUCKY_REPO:-https://github.com/sirpdboy/luci-app-lucky.git}"
LUCKY_BRANCH="${LUCKY_BRANCH:-main}"
case "$GIT_CLONE_RETRY_COUNT" in
  '' | *[!0-9]* | 0)
    echo "Error: GIT_CLONE_RETRY_COUNT must be a positive integer" >&2
    exit 1
    ;;
esac

warn() {
  printf '::warning::%s\n' "$*"
}

clone_with_retry() {
  local target_dir="$1"
  local attempt
  shift

  for ((attempt = 1; attempt <= GIT_CLONE_RETRY_COUNT; attempt++)); do
    rm -rf "$target_dir"
    if git clone "$@" "$target_dir"; then
      return 0
    fi

    if [ "$attempt" -lt "$GIT_CLONE_RETRY_COUNT" ]; then
      echo "Git clone failed; retrying ($((attempt + 1))/$GIT_CLONE_RETRY_COUNT): ${*: -1}" >&2
      sleep $((attempt * 2))
    fi
  done

  echo "Error: git clone failed after $GIT_CLONE_RETRY_COUNT attempts: ${*: -1}" >&2
  return 1
}

record_git_revision() {
  local repo_url="$1"
  local branch="$2"
  local checkout_dir="$3"
  local commit
  local revision

  commit="$(git -C "$checkout_dir" rev-parse HEAD)"
  printf -v revision '%s\t%s\t%s' "$repo_url" "$branch" "$commit"
  grep -Fqx -- "$revision" "$THIRD_PARTY_SOURCES_FILE" || printf '%s\n' "$revision" >> "$THIRD_PARTY_SOURCES_FILE"
}

clone_repository() {
  local repo_url="$1"
  local branch="$2"
  local target_dir="$3"

  clone_with_retry "$target_dir" \
    --depth=1 \
    --no-tags \
    --branch "$branch" \
    --single-branch \
    "$repo_url"
  record_git_revision "$repo_url" "$branch" "$target_dir"
}

# 稀疏克隆上游仓库中的几个目录，并复制到目标位置
# 用法：sparse_copy <仓库> <分支> <目标父目录> <源路径>...
sparse_copy() {
  local repo_url="$1"
  local branch="$2"
  local dest_parent="$3"
  local src_path
  local repodir="$PWD/.kangwrt-sparse.$$"
  shift 3

  clone_with_retry "$repodir" \
    --depth=1 \
    --no-tags \
    --branch "$branch" \
    --single-branch \
    --filter=blob:none \
    --sparse \
    "$repo_url"
  record_git_revision "$repo_url" "$branch" "$repodir"
  git -C "$repodir" sparse-checkout set "$@"

  mkdir -p "$dest_parent"
  for src_path in "$@"; do
    rm -rf "${dest_parent:?}/$(basename "$src_path")"
    cp -R "$repodir/$src_path" "$dest_parent/"
  done
  rm -rf "$repodir"
}

[ -f package/base-files/files/bin/config_generate ] || {
  echo "Error: 请在 OpenWrt 源码树的根目录下执行（当前目录：$PWD）" >&2
  exit 1
}
[ -d feeds/luci/modules ] || {
  echo "Error: 未找到 feeds/luci，请先执行 ./scripts/feeds update -a" >&2
  exit 1
}

mkdir -p "$(dirname "$THIRD_PARTY_SOURCES_FILE")"
printf 'Repository\tBranch\tCommit\n' > "$THIRD_PARTY_SOURCES_FILE"

# 使用 owrt 自带的 router-tool 和无线驱动。仅复制适用的首次启动脚本。
mkdir -p files/etc/uci-defaults
cp "$WORKSPACE/files/etc/uci-defaults/99-kangwrt-theme" files/etc/uci-defaults/
if [[ "$WRT_CONFIG" == IPQ60XX-WIFI-YES ]]; then
  cp "$WORKSPACE"/files/etc/uci-defaults/*-wifi files/etc/uci-defaults/
fi
chmod +x files/etc/uci-defaults/99-kangwrt-*

# maofan 主题与仪表盘：按主题作者的要求，把仓库 packages 目录放进 package/maofan
maofan_dir="package/maofan"
rm -rf "$maofan_dir"
maofan_checkout="$PWD/.kangwrt-maofan.$$"
clone_repository "$MAOFAN_REPO" "$MAOFAN_BRANCH" "$maofan_checkout"
mkdir -p "$maofan_dir"
cp -R "$maofan_checkout/packages/." "$maofan_dir/"
rm -rf "$maofan_checkout"
for maofan_package in luci-theme-maofan luci-app-maofan maofan-data maofan-stun; do
  [ -f "$maofan_dir/$maofan_package/Makefile" ] || {
    echo "Error: maofan 仓库中缺少 $maofan_package" >&2
    exit 1
  }
done

# maofan 主题菜单图标：把「组网」(admin/mesh) 从默认四宫格换成
# 三节点方形网状图标，与菜单里其它线性图标保持同一风格。
if ! python3 - "$maofan_dir/luci-theme-maofan/htdocs/luci-static/maofan/theme.js" <<'PY'
import sys

path = sys.argv[1]
mesh = (
    "M10.3 2.8H13.7A1.4 1.4 0 0 1 15.1 4.2V7.6A1.4 1.4 0 0 1 13.7 9H10.3"
    "A1.4 1.4 0 0 1 8.9 7.6V4.2A1.4 1.4 0 0 1 10.3 2.8Z "
    "M3.3 15H6.7A1.4 1.4 0 0 1 8.1 16.4V19.8A1.4 1.4 0 0 1 6.7 21.2H3.3"
    "A1.4 1.4 0 0 1 1.9 19.8V16.4A1.4 1.4 0 0 1 3.3 15Z "
    "M17.3 15H20.7A1.4 1.4 0 0 1 22.1 16.4V19.8A1.4 1.4 0 0 1 20.7 21.2H17.3"
    "A1.4 1.4 0 0 1 15.9 19.8V16.4A1.4 1.4 0 0 1 17.3 15Z "
    "M10.9 9L7 15M13.1 9L17 15M8.1 18.1H15.9"
)
anchors = [
    (
        "\t\tgeneric: 'M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z'",
        "\t\tgeneric: 'M4 4h6v6H4zM14 4h6v6h-6zM4 14h6v6H4zM14 14h6v6h-6z',\n"
        "\t\tmesh: '" + mesh + "'",
    ),
    (
        "\t\treturn ['status', 'system', 'services', 'network', 'nas', 'vpn', 'store'].find(function(k) {",
        "\t\treturn ['status', 'system', 'services', 'network', 'nas', 'vpn', 'store', 'mesh'].find(function(k) {",
    ),
]
with open(path, encoding="utf-8") as handle:
    text = handle.read()
for anchor, replacement in anchors:
    count = text.count(anchor)
    if count != 1:
        sys.exit("maofan menu icon anchor matched %d times, expected exactly 1" % count)
    text = text.replace(anchor, replacement, 1)
with open(path, "w", encoding="utf-8", newline="") as handle:
    handle.write(text)
PY
then
  warn "未找到 maofan 的菜单图标位置，跳过组网图标。"
fi

# 给 theme.js 的版本串加后缀，避免浏览器继续使用缓存里的旧图标表。
maofan_footer="$maofan_dir/luci-theme-maofan/ucode/template/themes/maofan/footer.ut"
if [ -f "$maofan_footer" ] && ! grep -q 'theme\.js?v=[^"]*-mesh' "$maofan_footer"; then
  sed -i -E 's#(theme\.js\?v=[^"]*)"#\1-mesh"#' "$maofan_footer"
fi

# eMMC 健康检测：仓库根目录就是 LuCI 包本身
emmc_health_dir="package/luci-app-emmc-health"
rm -rf "$emmc_health_dir"
clone_repository "$EMMC_HEALTH_REPO" "$EMMC_HEALTH_BRANCH" "$emmc_health_dir"
rm -rf "$emmc_health_dir/.git" "$emmc_health_dir/dist" "$emmc_health_dir/tools" \
  "$emmc_health_dir/Screenshot.png" "$emmc_health_dir/logo.png"
[ -f "$emmc_health_dir/Makefile" ] || {
  echo "Error: 未取得 luci-app-emmc-health" >&2
  exit 1
}
# 上游给 iStoreOS 写了 luci-js-deps 依赖，owrt 的 LuCI 没有这个包；
# 页面本身只用到 luci-base 提供的 view 和 fs，去掉即可。
if grep -q "luci-js-deps" "$emmc_health_dir/Makefile"; then
  if ! python3 - "$emmc_health_dir/Makefile" <<'PY'
import re
import sys

path = sys.argv[1]
with open(path, encoding="utf-8") as handle:
    text = handle.read()
text, count = re.subn(r"\s*\+luci-js-deps\b", "", text)
if count == 0:
    sys.exit("luci-js-deps dependency was not found")
with open(path, "w", encoding="utf-8", newline="") as handle:
    handle.write(text)
PY
  then
    echo "Error: 未能移除 luci-app-emmc-health 的 luci-js-deps 依赖" >&2
    exit 1
  fi
fi

# Lucky：端口转发 / DDNS / 反向代理（后台包 + LuCI 页面）
sparse_copy "$LUCKY_REPO" "$LUCKY_BRANCH" package \
  lucky \
  luci-app-lucky
[ -f package/lucky/Makefile ] || {
  echo "Error: 未取得 lucky" >&2
  exit 1
}
[ -f package/luci-app-lucky/Makefile ] || {
  echo "Error: 未取得 luci-app-lucky" >&2
  exit 1
}
