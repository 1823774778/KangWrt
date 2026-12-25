#!/usr/bin/env bash
# KangWrt 固件定制脚本：在 OpenWrt 源码树的根目录下执行。
# 用法：scripts/kangwrt.sh [机型配置文件] [通用配置文件]
#
# 改写自 laipeng668/openwrt-ci-roc 的 Roc-script.sh
#（MIT License，Copyright (c) 2019-2020 P3TERX <https://p3terx.com>）。
set -Eeuo pipefail

trap 'echo "Error: KangWrt 定制脚本在第 $LINENO 行失败" >&2' ERR

WORKSPACE="${GITHUB_WORKSPACE:-$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)}"
DEVICE_CONFIG_FILE="${1:-${CONFIG_FILE:-}}"
GENERAL_CONFIG_FILE="${2:-${GENERAL_CONFIG_FILE:-configs/General.config}}"
GIT_CLONE_RETRY_COUNT="${GIT_CLONE_RETRY_COUNT:-3}"
THIRD_PARTY_SOURCES_FILE="${THIRD_PARTY_SOURCES_FILE:-$PWD/third-party-sources.txt}"

# 以下默认值都可以用环境变量覆盖
KANGWRT_IP="${KANGWRT_IP:-192.168.10.1}"
KANGWRT_HOSTNAME="${KANGWRT_HOSTNAME:-KangWrt}"
KANGWRT_SSID="${KANGWRT_SSID:-KangWrt}"
KANGWRT_WIFI_KEY="${KANGWRT_WIFI_KEY:-12345678}"
KANGWRT_RELEASES_URL="${KANGWRT_RELEASES_URL:-https://github.com/${GITHUB_REPOSITORY:-1823774778/KangWrt}/releases}"

# 中继 AP 模式（luci-app-router-tool）和雅典娜指示灯控制（luci-app-athena-led）
# 来自 VIKINGYFY/immortalwrt 的 package/emortal 目录，LiBwrt 源码本身不带这两个包。
ROUTER_TOOL_REPO="${ROUTER_TOOL_REPO:-https://github.com/VIKINGYFY/immortalwrt.git}"
ROUTER_TOOL_BRANCH="${ROUTER_TOOL_BRANCH:-owrt}"
# maofan 主题与仪表盘
MAOFAN_REPO="${MAOFAN_REPO:-https://github.com/huladabang/luci-theme-maofan.git}"
MAOFAN_BRANCH="${MAOFAN_BRANCH:-main}"
# eMMC 健康检测
EMMC_HEALTH_REPO="${EMMC_HEALTH_REPO:-https://github.com/adminchenyu/eMMC-Health.git}"
EMMC_HEALTH_BRANCH="${EMMC_HEALTH_BRANCH:-main}"
# Lucky：端口转发 / DDNS / 反向代理
LUCKY_REPO="${LUCKY_REPO:-https://github.com/sirpdboy/luci-app-lucky.git}"
LUCKY_BRANCH="${LUCKY_BRANCH:-main}"
# 雅典娜 RE-CS-02 使用的 DD-WRT 版 ath11k 固件
GWRT_FIRMWARE_REPO="${GWRT_FIRMWARE_REPO:-https://github.com/rothdren-lion/gwrt-immortalwrt.git}"
GWRT_FIRMWARE_BRANCH="${GWRT_FIRMWARE_BRANCH:-master}"

case "$GIT_CLONE_RETRY_COUNT" in
  '' | *[!0-9]* | 0)
    echo "Error: GIT_CLONE_RETRY_COUNT must be a positive integer" >&2
    exit 1
    ;;
esac

warn() {
  printf '::warning::%s\n' "$*"
}

# 精确替换一段文本：旧文本必须恰好出现一次，避免上游改动后改错位置
replace_exact() {
  local file="$1"
  local old="$2"
  local new="$3"

  python3 - "$file" "$old" "$new" <<'PY'
import sys

path, old, new = sys.argv[1:4]
with open(path, encoding="utf-8") as handle:
    text = handle.read()
count = text.count(old)
if count != 1:
    sys.exit("text anchor matched %d times, expected exactly 1" % count)
with open(path, "w", encoding="utf-8", newline="") as handle:
    handle.write(text.replace(old, new, 1))
PY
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
    rm -rf "$dest_parent/$(basename "$src_path")"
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

# 默认管理地址与主机名
sed -i "s/192\.168\.1\.1/${KANGWRT_IP//./\\.}/g" package/base-files/files/bin/config_generate
sed -i "s/hostname='.*'/hostname='${KANGWRT_HOSTNAME}'/g" package/base-files/files/bin/config_generate

# 概览页的固件版本后面加上 KangWrt 标识和编译时间
luci_system_js="feeds/luci/modules/luci-mod-status/htdocs/luci-static/resources/view/status/include/10_system.js"
firmware_version_anchor="_('Firmware Version'), (L.isObject(boardinfo.release) ? boardinfo.release.description + ' / ' : '') + (luciversion || ''),"
build_time="$(date '+%Y-%m-%d_%H:%M:%S')"
firmware_version_new="$(cat <<EOF
_('Firmware Version'),
            E('span', {}, [
                (L.isObject(boardinfo.release) ? boardinfo.release.description + ' / ' : '') + (luciversion || '') + ' / ',
                E('a', {
                    href: '${KANGWRT_RELEASES_URL}',
                    target: '_blank',
                    rel: 'noopener noreferrer'
                }, [ 'KangWrt_${build_time}' ])
            ]),
EOF
)"
if ! replace_exact "$luci_system_js" "$firmware_version_anchor" "$firmware_version_new"; then
  warn "未找到 LuCI 概览页的固件版本位置，跳过编译署名。"
fi

# 仓库 files 目录中的文件会原样并入固件根目录
if [ -d "$WORKSPACE/files" ]; then
  cp -R "$WORKSPACE/files/." package/base-files/files/
  # NSS ECM 只存在于高通机型，MTK 构建不要留下无效的启动链接
  if ! grep -q '^CONFIG_TARGET_qualcommax=y' "$DEVICE_CONFIG_FILE" 2>/dev/null; then
    rm -f package/base-files/files/etc/rc.d/S26qca-nss-ecm
  fi
fi

# 默认 Wi-Fi：LiBwrt 出厂是开放网络 LibWrt，这里改为加密网络并设置名称和密码
wifi_generator="package/network/config/wifi-scripts/files/lib/wifi/mac80211.uc"
if ! python3 - "$wifi_generator" "$KANGWRT_SSID" "$KANGWRT_WIFI_KEY" <<'PY'
import sys

path, ssid, key = sys.argv[1:4]
replacements = [
    ('set ${si}.ssid=\'${defaults?.ssid || "LibWrt"}\'',
     'set ${si}.ssid=\'${defaults?.ssid || "%s"}\'' % ssid),
    ("set ${si}.encryption='${defaults?.encryption || encryption}'",
     "set ${si}.encryption='${defaults?.encryption || (band_name == '6g' ? encryption : \"psk2+ccmp\")}'"),
    ('set ${si}.key=\'${defaults?.key || ""}\'',
     'set ${si}.key=\'${defaults?.key || "%s"}\'' % key),
]
with open(path, encoding="utf-8") as handle:
    text = handle.read()
missing = [old for old, _ in replacements if text.count(old) != 1]
if missing:
    sys.exit("wifi default anchors not found exactly once: %r" % missing)
for old, new in replacements:
    text = text.replace(old, new, 1)
with open(path, "w", encoding="utf-8", newline="") as handle:
    handle.write(text)
PY
then
  warn "未找到 LiBwrt 的默认 Wi-Fi 设置位置，固件将使用源码自带的默认 Wi-Fi（名称 LibWrt、无密码）。"
fi

# 生成器默认把 5G 频宽限制在 80MHz。这里在生成默认无线配置时按机型
# 给信道和频宽：雅典娜的 QCN9074 用 5.2G 160MHz，内置 5G 用 5.8G 80MHz；
# 亚瑟的 5G 用 5.8G 信道 149。射频一被识别就写入，不依赖启动时序。
if ! python3 - "$wifi_generator" <<'PY'
import sys

path = sys.argv[1]
old = (
    '\t\tlet channel = rband.default_channel ?? "auto";\n'
    '\n'
    '\t\tlet width = band.max_width;\n'
    '\t\tif (band_name == "2G")\n'
    '\t\t\twidth = 20;\n'
    '\t\telse if (width > 80)\n'
    '\t\t\twidth = 80;\n'
)
new = (
    '\t\tlet channel = rband.default_channel ?? "auto";\n'
    '\n'
    '\t\t// 京东云机型固定 5.8G 信道：雅典娜内置 5G 用 149，亚瑟 5G 用 149；\n'
    '\t\t// 雅典娜的 QCN9074 额外用 5.2G 160MHz（信道 44）\n'
    "\t\tlet athena = board.model?.id == 'jdcloud,re-cs-02' && band_name == '5G';\n"
    '\t\tlet athena_5g160 = athena && band.max_width >= 160;\n'
    "\t\tlet arthur = board.model?.id == 'jdcloud,re-ss-01' && band_name == '5G';\n"
    '\t\tif (athena)\n'
    '\t\t\tchannel = athena_5g160 ? 44 : 149;\n'
    '\t\telse if (arthur)\n'
    '\t\t\tchannel = 149;\n'
    '\n'
    '\t\tlet width = band.max_width;\n'
    '\t\tif (band_name == "2G")\n'
    '\t\t\twidth = 20;\n'
    '\t\telse if (athena_5g160)\n'
    '\t\t\twidth = 160;\n'
    '\t\telse if (width > 80)\n'
    '\t\t\twidth = 80;\n'
)
with open(path, encoding="utf-8") as handle:
    text = handle.read()
if text.count(old) != 1:
    sys.exit("wifi channel/width anchor matched %d times, expected exactly 1" % text.count(old))
with open(path, "w", encoding="utf-8", newline="") as handle:
    handle.write(text.replace(old, new, 1))
PY
then
  warn "未找到 Wi-Fi 默认信道生成逻辑，京东云机型将使用源码默认信道和频宽。"
fi

# 中继 AP 模式与雅典娜指示灯控制
sparse_copy "$ROUTER_TOOL_REPO" "$ROUTER_TOOL_BRANCH" package/emortal \
  package/emortal/luci-app-router-tool \
  package/emortal/luci-app-athena-led
[ -f package/emortal/luci-app-router-tool/Makefile ] || {
  echo "Error: 未取得 luci-app-router-tool" >&2
  exit 1
}
[ -f package/emortal/luci-app-athena-led/Makefile ] || {
  echo "Error: 未取得 luci-app-athena-led" >&2
  exit 1
}

luci_overview_template="feeds/luci/modules/luci-mod-status/ucode/template/admin_status/index.ut"
luci_wireless_js="feeds/luci/modules/luci-mod-network/htdocs/luci-static/resources/view/network/wireless.js"
luci_interfaces_js="feeds/luci/modules/luci-mod-network/htdocs/luci-static/resources/view/network/interfaces.js"
luci_status_index_js="feeds/luci/modules/luci-mod-status/htdocs/luci-static/resources/view/status/index.js"
luci_ports_js="feeds/luci/modules/luci-mod-status/htdocs/luci-static/resources/view/status/include/29_ports.js"

# 上游 router-tool 的补丁按 LuCI master 编写，而 LiBwrt 使用 immortalwrt/luci 25.12，
# 部分上下文和写法不同。这里根据当前 LuCI 源码自动调整补丁旧内容一侧，
# 新增代码保持上游原样。
adapt_router_tool_patches() {
  local patches_dir="$1"
  local router_tool_overview_patch="$patches_dir/003-align-overview-port-traffic-counters.patch"
  if [ -f "$router_tool_overview_patch" ]; then
    if ! python3 - "$router_tool_overview_patch" "$luci_overview_template" <<'PY'
import re
import sys

patch_path, template_path = sys.argv[1:3]
with open(template_path, encoding="utf-8") as handle:
    template = handle.read()

legacy_view = (
    "<script>\n"
    "\tL.require('ui').then(function(ui) {\n"
    "\t\tstatusUI = ui;\n"
    "\t\tui.instantiateView('status/index');"
)
new_view = (
    "<script>\n"
    "\tL.require('ui').then(function(ui) {\n"
    "\t\tui.instantiateView('status/index');"
)

if legacy_view in template:
    sys.exit(0)

if new_view not in template:
    sys.exit("overview template anchor not found")

with open(patch_path, encoding="utf-8") as handle:
    patch = handle.read()

if "statusUI = ui;" not in patch:
    sys.exit(0)

lines = patch.splitlines(keepends=True)
out = []
changed = False
i = 0
while i < len(lines):
    line = lines[i]
    if line.startswith("@@ -") and i + 1 < len(lines):
        j = i + 1
        hunk = []
        while j < len(lines) and not (
            lines[j].startswith("@@ ")
            or lines[j].startswith("--- ")
            or lines[j].startswith("+++ ")
            or lines[j].startswith("diff --git ")
        ):
            hunk.append(lines[j])
            j += 1
        if (
            any(l.startswith(" ") and l.strip() == "statusUI = ui;" for l in hunk)
            and any("instantiateView('status/index')" in l for l in hunk)
        ):
            new_hunk = [
                l for l in hunk
                if not (l.startswith(" ") and l.strip() == "statusUI = ui;")
            ]
            match = re.match(r"^@@ -(\d+),(\d+) \+(\d+),(\d+) @@(.*)$", line.splitlines()[0])
            if not match:
                sys.exit("unexpected hunk header")
            _, old_count, _, new_count, tail = match.groups()
            template_line = template[: template.index(new_view)].count("\n") + 1
            header = f"@@ -{template_line},{int(old_count) - 1} +{template_line},{int(new_count) - 1} @@{tail}\n"
            out.append(header)
            out.extend(new_hunk)
            changed = True
            i = j
            continue
    out.append(line)
    i += 1

if not changed:
    sys.exit("matching overview hunk not found")

with open(patch_path, "w", encoding="utf-8", newline="") as handle:
    handle.writelines(out)
PY
    then
      warn "未找到可兼容的 router-tool overview 补丁，跳过模板补丁适配。"
    fi
  fi

  # router-tool 的无线页面补丁按旧版 LuCI 写法匹配源码，而当前
  # immortalwrt/luci 25.12 的 wireless.js 已改为 L.itemlist，并且删除了
  # 旧版里的 btns.length 保护行。按实际源码转换补丁旧内容一侧，新增代码保持上游原样。
  if ! python3 - "$patches_dir" "$luci_wireless_js" <<'PY'
import glob
import os
import re
import sys

patches_dir, wireless_path = sys.argv[1:3]
with open(wireless_path, encoding="utf-8") as handle:
    wireless = handle.read()

if "L.itemlist(" in wireless:
    old_style, new_style = "ui.itemlist(", "L.itemlist("
elif "ui.itemlist(" in wireless:
    old_style, new_style = "L.itemlist(", "ui.itemlist("
else:
    old_style = new_style = None

has_btns_guard = "if (btns.length < 3) return;" in wireless

changed = False
for path in sorted(glob.glob(os.path.join(patches_dir, "*.patch"))):
    with open(path, encoding="utf-8") as handle:
        lines = handle.readlines()
    updated = []
    file_changed = False
    i = 0
    while i < len(lines):
        line = lines[i]
        if line.startswith("@@ -") and i + 1 < len(lines):
            j = i + 1
            hunk = []
            while j < len(lines) and not (
                lines[j].startswith("@@ ")
                or lines[j].startswith("--- ")
                or lines[j].startswith("+++ ")
                or lines[j].startswith("diff --git ")
            ):
                hunk.append(lines[j])
                j += 1
            if not has_btns_guard:
                new_hunk = []
                for hl in hunk:
                    if hl.startswith("-") and hl[1:].strip() == "if (btns.length < 3) return;":
                        match = re.match(r"^@@ -(\d+),(\d+) \+(\d+),(\d+) @@(.*)$", line.splitlines()[0])
                        if not match:
                            sys.exit("unexpected hunk header")
                        a, b, c, d, tail = match.groups()
                        line = f"@@ -{a},{int(b) - 1} +{c},{d} @@{tail}\n"
                        file_changed = True
                        continue
                    new_hunk.append(hl)
                hunk = new_hunk
            if old_style:
                new_hunk = []
                for hl in hunk:
                    # 只调整补丁旧内容（上下文或删除行），新增行保持上游原样
                    if (hl.startswith(" ") or hl.startswith("-")) and old_style in hl:
                        hl = hl.replace(old_style, new_style)
                        file_changed = True
                    new_hunk.append(hl)
                hunk = new_hunk
            updated.append(line)
            updated.extend(hunk)
            i = j
            continue
        updated.append(line)
        i += 1
    if file_changed:
        with open(path, "w", encoding="utf-8", newline="") as handle:
            handle.writelines(updated)
        changed = True

if not changed:
    sys.exit(0)
PY
  then
    warn "未找到可兼容的 router-tool 无线补丁，跳过无线补丁适配。"
  fi
}

# 模拟 luci.mk 的 Build/Prepare：复制包内文件与当前 LuCI 页面，再按顺序应用补丁。
# 用于确认上游 router-tool 是否与当前 LiBwrt 的 LuCI 兼容。
router_tool_patches_apply() {
  local pkg_dir
  local tmp_dir
  local d
  local p
  local rc=0

  pkg_dir="$(cd "$1" && pwd)"
  tmp_dir="$(mktemp -d)"
  for d in luasrc ucode htdocs root src; do
    if [ -d "$pkg_dir/$d" ]; then
      mkdir -p "$tmp_dir/$d"
      cp -R "$pkg_dir/$d/." "$tmp_dir/$d/"
    fi
  done
  mkdir -p "$tmp_dir/htdocs/luci-static/resources/view/network" \
    "$tmp_dir/htdocs/luci-static/resources/view/status" \
    "$tmp_dir/root/usr/share/ucode/luci/template/admin_status"
  cp -f "$luci_interfaces_js" "$tmp_dir/htdocs/luci-static/resources/view/network/interfaces-router-tool.js"
  cp -f "$luci_wireless_js" "$tmp_dir/htdocs/luci-static/resources/view/network/wireless-router-tool.js"
  cp -f "$luci_status_index_js" "$tmp_dir/htdocs/luci-static/resources/view/status/index-router-tool.js"
  cp -f "$luci_ports_js" "$tmp_dir/htdocs/luci-static/resources/view/status/ports-router-tool.js"
  cp -f "$luci_overview_template" "$tmp_dir/root/usr/share/ucode/luci/template/admin_status/overview-router-tool.ut"

  for p in "$pkg_dir"/patches/*.patch; do
    [ -f "$p" ] || continue
    if ! (cd "$tmp_dir" && patch -p1 --batch --forward -s < "$p"); then
      rc=1
      break
    fi
  done
  rm -rf "$tmp_dir"
  return "$rc"
}

if ! adapt_router_tool_patches "package/emortal/luci-app-router-tool/patches"; then
  warn "router-tool 补丁自动适配失败，将尝试自动回退。"
fi

if router_tool_patches_apply "package/emortal/luci-app-router-tool"; then
  echo "router-tool 补丁校验通过，使用上游最新版本。"
else
  echo "::warning::上游 router-tool 补丁与当前 LuCI 不兼容，自动回退到最近可用提交。"
  router_tool_history_dir="$PWD/.kangwrt-router-tool-history.$$"
  rm -rf "$router_tool_history_dir"
  mkdir -p "$router_tool_history_dir"
  if git init -q "$router_tool_history_dir" &&
    git -C "$router_tool_history_dir" remote add origin "$ROUTER_TOOL_REPO" &&
    git -C "$router_tool_history_dir" fetch -q --depth=100 --filter=blob:none origin "$ROUTER_TOOL_BRANCH" &&
    git -C "$router_tool_history_dir" sparse-checkout init --cone &&
    git -C "$router_tool_history_dir" sparse-checkout set \
      package/emortal/luci-app-router-tool package/emortal/luci-app-athena-led; then
    router_tool_commits="$(git -C "$router_tool_history_dir" log --format=%H FETCH_HEAD -- package/emortal/luci-app-router-tool 2>/dev/null || true)"
    for router_tool_sha in $router_tool_commits; do
      git -C "$router_tool_history_dir" checkout -q -f "$router_tool_sha" 2>/dev/null || continue
      candidate_pkg="$router_tool_history_dir/package/emortal/luci-app-router-tool"
      candidate_led="$router_tool_history_dir/package/emortal/luci-app-athena-led"
      [ -f "$candidate_pkg/Makefile" ] && [ -f "$candidate_led/Makefile" ] || continue
      adapt_router_tool_patches "$candidate_pkg/patches" >/dev/null 2>&1 || continue
      if router_tool_patches_apply "$candidate_pkg" >/dev/null 2>&1; then
        rm -rf package/emortal/luci-app-router-tool package/emortal/luci-app-athena-led
        cp -R "$candidate_pkg" package/emortal/
        cp -R "$candidate_led" package/emortal/
        echo "已自动回退到 router-tool 提交 ${router_tool_sha:0:12}。"
        break
      fi
    done
  fi
  rm -rf "$router_tool_history_dir"
  if ! router_tool_patches_apply "package/emortal/luci-app-router-tool"; then
    echo "Error: 未找到与当前 LuCI 兼容的 router-tool 版本" >&2
    exit 1
  fi
fi

# router-tool 出厂会给高通平台打开防火墙的流量卸载开关。
# LiBwrt 的加速由 NSS ECM 负责，这里去掉这项预设，保持 LiBwrt 原有的加速方式。
router_tool_presets="package/emortal/luci-app-router-tool/root/usr/share/router-tool/auto.json"
if ! python3 - "$router_tool_presets" <<'PY'
import json
import sys

path = sys.argv[1]
with open(path, encoding="utf-8") as handle:
    data = json.load(handle)
qualcommax = data.get("platform_defaults", {}).get("qualcommax")
if qualcommax is None or "firewall" not in qualcommax:
    sys.exit("expected platform_defaults.qualcommax.firewall was not found")
del qualcommax["firewall"]
with open(path, "w", encoding="utf-8") as handle:
    json.dump(data, handle, ensure_ascii=False, indent="\t")
    handle.write("\n")
PY
then
  warn "未找到 router-tool 的高通平台防火墙预设，未做调整。"
fi

# router-tool 的控制器接管了 LuCI 全局的 apply/confirm/revert 动作，但用了
# ucode 2026.07.09 不支持的数组解构声明，导致所有「保存并应用」报语法错误。
# 这里展开成等价的多条 const 声明，兼容 LibWrt 自带的 ucode。
router_tool_ucode="package/emortal/luci-app-router-tool/root/usr/share/ucode/luci/controller/admin/router_tool.uc"
if ! python3 - "$router_tool_ucode" <<'PY'
import re
import sys

path = sys.argv[1]
with open(path, encoding="utf-8") as handle:
    text = handle.read()

pattern = re.compile(
    r"^(\s*)const\s*([\[\{])\s*kind\s*,\s*sid\s*,\s*key\s*,\s*value\s*[\]\}]\s*=\s*change;\s*$",
    re.M,
)
matches = pattern.findall(text)
if len(matches) != 1:
    sys.exit("router-tool destructuring anchor matched %d times, expected exactly 1" % len(matches))


def expand(match):
    indent, opener = match.group(1), match.group(2)
    if opener == "[":
        values = ("change[0]", "change[1]", "change[2]", "change[3]")
    else:
        values = ("change.kind", "change.sid", "change.key", "change.value")
    return "\n".join(
        "%sconst %s = %s;" % (indent, name, value)
        for name, value in zip(("kind", "sid", "key", "value"), values)
    )


text = pattern.sub(expand, text, count=1)
with open(path, "w", encoding="utf-8", newline="") as handle:
    handle.write(text)
PY
then
  warn "未找到 router-tool 的解构声明，跳过 ucode 兼容修正。"
fi

# LiBwrt 的 LuCI 没有提供 wifi.channels 模块，router-tool 的可选频道规划
# 校验会抛错，导致无线「保存并应用」返回 500。模块缺失时直接跳过校验。
if ! python3 - "$router_tool_ucode" <<'PY'
import sys

path = sys.argv[1]
anchor = (
    "\tconst radio_utils = import('wifi.utils');\n"
    "\tconst channels = import('wifi.channels');\n"
)
replacement = (
    "\tlet radio_utils, channels;\n"
    "\ttry {\n"
    "\t\tradio_utils = import('wifi.utils');\n"
    "\t\tchannels = import('wifi.channels');\n"
    "\t}\n"
    "\tcatch (e) {\n"
    "\t\treturn;\n"
    "\t}\n"
)
with open(path, encoding="utf-8") as handle:
    text = handle.read()
count = text.count(anchor)
if count != 1:
    sys.exit("router-tool wifi module anchor matched %d times, expected exactly 1" % count)
with open(path, "w", encoding="utf-8", newline="") as handle:
    handle.write(text.replace(anchor, replacement, 1))
PY
then
  warn "未找到 router-tool 的频道校验模块引用，跳过兼容修正。"
fi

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

# maofan 仪表盘的流量加速卡片只认防火墙卸载、SFE 和 turboacc，不认识 NSS。
# 补一个 NSS ECM 判断，避免开着 NSS 硬件加速却显示「已关闭」。
if ! python3 - "$maofan_dir/maofan-data/root/usr/share/maofan/snapshot.uc" <<'PY'
import sys

path = sys.argv[1]
anchor = "\telse if (fw_hw || ta_fp == 'hw' || ta_fp == 'hnat' || ta_fp == 'flow_offloading_hw')"
inserted = (
    "\telse if (fs.access('/sys/module/ecm'))\n"
    "\t\toffload = { enabled: true, mode: 'hw', label: 'NSS 硬件加速' };\n"
) + anchor
with open(path, encoding="utf-8") as handle:
    text = handle.read()
count = text.count(anchor)
if count != 1:
    sys.exit("maofan acceleration anchor matched %d times, expected exactly 1" % count)
with open(path, "w", encoding="utf-8", newline="") as handle:
    handle.write(text.replace(anchor, inserted, 1))
PY
then
  warn "未找到 maofan 的流量加速判断位置，跳过 NSS 识别。"
fi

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
# 上游给 iStoreOS 写了 luci-js-deps 依赖，LibWrt 的 LuCI 没有这个包；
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

# 雅典娜的 5.8G 内置射频和 5.2G QCN9074 需要 DD-WRT 版 ath11k 固件
sparse_copy "$GWRT_FIRMWARE_REPO" "$GWRT_FIRMWARE_BRANCH" package \
  package/ath11k-firmware-ipq6018-ddwrt \
  package/ath11k-firmware-qcn9074-ddwrt
[ -f package/ath11k-firmware-ipq6018-ddwrt/Makefile ] || {
  echo "Error: 未取得 ath11k-firmware-ipq6018-ddwrt" >&2
  exit 1
}
[ -f package/ath11k-firmware-qcn9074-ddwrt/Makefile ] || {
  echo "Error: 未取得 ath11k-firmware-qcn9074-ddwrt" >&2
  exit 1
}

# DD-WRT 固件自带通用 board-2.bin，会覆盖 ipq-wifi 的设备校准数据。
# 把雅典娜的 board 文件放到根文件系统 overlay，最后覆盖回去。
if grep -q 'DEVICE_jdcloud_re-cs-02=y' "$DEVICE_CONFIG_FILE" 2>/dev/null; then
  ipq_wifi_commit="$(sed -n 's/^PKG_SOURCE_VERSION:=//p' package/firmware/ipq-wifi/Makefile | head -n1)"
  board_base="https://raw.githubusercontent.com/openwrt/firmware_qca-wireless/${ipq_wifi_commit}"
  for spec in \
    "board-jdcloud_re-cs-02.qcn9074:files/lib/firmware/ath11k/QCN9074/hw1.0/board-2.bin" \
    "board-jdcloud_re-cs-02.ipq6018:files/lib/firmware/ath11k/IPQ6018/hw1.0/board-2.bin" \
    "board-jdcloud_re-cs-02.ipq6018:files/lib/firmware/IPQ6018/board-2.bin"; do
    board_src="${spec%%:*}"
    board_dest="${spec#*:}"
    mkdir -p "$(dirname "$PWD/$board_dest")"
    if curl -fsSL --retry 3 "$board_base/$board_src" -o "$PWD/$board_dest"; then
      :
    else
      rm -f "$PWD/$board_dest"
      warn "未能下载 $board_src，设备校准数据可能仍被通用 board-2.bin 覆盖。"
    fi
  done
fi

# Wi-Fi 漫游组网插件（zwmesh 仓库，包名仍是 wifiroam / luci-app-wifiroam）
if ! grep -q '^src-git zwmesh ' feeds.conf.default; then
  echo 'src-git zwmesh https://github.com/1823774778/zwmesh.git;main' >> feeds.conf.default
fi

# feeds update 偶尔会遇到 GitHub SSL 超时，失败时清掉未完成的目录再重试
feeds_retry() {
  local attempt d
  for attempt in 1 2 3; do
    if "$@"; then
      return 0
    fi
    if [ "$attempt" -eq 3 ]; then
      echo "Error: $* 连续 3 次失败" >&2
      return 1
    fi
    echo "::warning::$* 第 $attempt 次失败，清理未完成的 feed 后重试。" >&2
    for d in feeds/*/; do
      [ -d "$d/.git" ] || rm -rf "$d"
    done
    sleep $((attempt * 15))
  done
}
feeds_retry ./scripts/feeds update -a
./scripts/feeds install -a

# feed 包必须真正安装到 package/feeds 下，否则 make defconfig 会静默丢弃
# 对应的 CONFIG_PACKAGE_*，最终固件里就没有这些插件。
for package_dir in \
  package/feeds/zwmesh/luci-app-wifiroam \
  package/feeds/zwmesh/wifiroam; do
  if [ ! -e "$package_dir" ]; then
    echo "Error: feed 包未安装：$package_dir" >&2
    exit 1
  fi
done

# LuCI 软件包页面最终调用 package-manager-call。这里给 apk 的
# install/update/upgrade 加上 --allow-untrusted，使上传的第三方 apk
# 不再因缺少签名而被拒绝。
package_manager_call="package/feeds/luci/luci-app-package-manager/root/usr/libexec/package-manager-call"
if ! python3 - "$package_manager_call" <<'PY'
import sys

path = sys.argv[1]
anchor = '\t\t\tcmd="$ipkg_bin"\n'
inserted = anchor + (
    '\n'
    '\t\t\t# 允许安装未签名的 apk 包\n'
    '\t\t\tif [ "$ipkg_bin" = "apk" ]; then\n'
    '\t\t\t\tcase "$action" in\n'
    '\t\t\t\t\tinstall|update|upgrade)\n'
    '\t\t\t\t\t\tcmd="$cmd --allow-untrusted"\n'
    '\t\t\t\t\t;;\n'
    '\t\t\t\tesac\n'
    '\t\t\tfi\n'
)
with open(path, encoding="utf-8") as handle:
    text = handle.read()
count = text.count(anchor)
if count != 1:
    sys.exit("package-manager-call anchor matched %d times, expected exactly 1" % count)
with open(path, "w", encoding="utf-8", newline="") as handle:
    handle.write(text.replace(anchor, inserted, 1))
PY
then
  warn "未找到 package-manager-call，跳过 apk 签名检查修正。"
fi

# NSS 源码包在 ImmortalWrt 镜像上已下架（403/404），Codelinaro 的 GitLab
# 在 GitHub Actions 上又偶发 502。统一改从 CodeLinaro 的 GitHub 镜像取源码，
# 并跳过镜像 tarball 哈希校验；版本仍由各 Makefile 的 PKG_SOURCE_VERSION 固定。
patch_nss_source() {
  local package="$1"
  local old_url="$2"
  local new_url="$3"
  local makefile=""
  local candidate

  for candidate in "package/feeds/nss_packages/$package/Makefile" \
    "feeds/nss_packages/$package/Makefile"; do
    if [ -f "$candidate" ]; then
      makefile="$candidate"
      break
    fi
  done
  if [ -z "$makefile" ]; then
    warn "未找到 $package 的 Makefile，跳过下载源修正。"
    return 0
  fi

  if ! python3 - "$makefile" "$old_url" "$new_url" <<'PY'
import re
import sys

path, old_url, new_url = sys.argv[1:4]
with open(path, encoding="utf-8") as handle:
    text = handle.read()
anchor = "PKG_SOURCE_URL:=" + old_url
if text.count(anchor) != 1:
    sys.exit("%s: expected %r exactly once, found %d" % (path, anchor, text.count(anchor)))
text = text.replace(anchor, "PKG_SOURCE_URL:=" + new_url, 1)
text, count = re.subn(r"^PKG_MIRROR_HASH:=.*$", "PKG_MIRROR_HASH:=skip", text, flags=re.M)
if count == 0:
    sys.exit("%s: no PKG_MIRROR_HASH line found" % path)
with open(path, "w", encoding="utf-8", newline="") as handle:
    handle.write(text)
PY
  then
    warn "未能修正 $package 的下载源，下载可能仍会失败。"
  fi
}

patch_nss_source qca-nss-drv \
  "https://git.codelinaro.org/clo/qsdk/oss/lklm/nss-drv.git" \
  "https://github.com/CodeLinaro-mirror/qsdk_oss_lklm_nss-drv.git"
patch_nss_source qca-nss-clients \
  "https://git.codelinaro.org/clo/qsdk/oss/lklm/nss-clients.git" \
  "https://github.com/CodeLinaro-mirror/qsdk_oss_lklm_nss-clients.git"
patch_nss_source qca-nss-crypto \
  "https://git.codelinaro.org/clo/qsdk/oss/lklm/nss-crypto.git" \
  "https://github.com/CodeLinaro-mirror/qsdk_oss_lklm_nss-crypto.git"
patch_nss_source qca-nss-ecm \
  "https://git.codelinaro.org/clo/qsdk/oss/lklm/qca-nss-ecm.git" \
  "https://github.com/CodeLinaro-mirror/qsdk_oss_lklm_qca-nss-ecm.git"

echo "KangWrt 定制完成"
echo "  管理地址：$KANGWRT_IP"
echo "  主机名：$KANGWRT_HOSTNAME"
echo "  默认 Wi-Fi：$KANGWRT_SSID"
