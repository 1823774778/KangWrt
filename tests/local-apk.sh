#!/usr/bin/env bash
# 在 LuCI 源码副本中运行真实调用脚本，以测试替身记录参数，不安装软件包。
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
src=applications/luci-app-package-manager/root/usr/libexec/package-manager-call
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
mkdir -p "$tmp/$(dirname "$src")"
cp "${1:?请提供 LuCI 源码目录}/$src" "$tmp/$src"
cd "$tmp"
patch --batch --forward --fuzz=0 -p1 < "$root/patches/luci-local-apk.patch"
# 与 Ubuntu 构建机使用相同的解析器，避免 Git Bash 的 sh 掩盖语法差异。
dash -n "$src"
# 使用私有临时目录替代路由器的 /tmp，并模拟 jshn、文件锁及包管理器。
sed -e 's@^\. /usr/share/libubox/jshn.sh@. ./mock.sh@' \
    -e 's@/usr/bin/apk@./has-apk@g; s@/tmp/@./@g' "$src" > call.sh
cat > mock.sh <<'EOF'
apk() { echo "apk $*" > invoked; }
opkg() { echo "opkg $*" > invoked; }
flock() {
  [ "$1" = -x ] && [ "$2" = 9 ] && printf locked >&9
}
json_init() { :; }
json_add_int() { :; }
json_add_string() { :; }
json_dump() { :; }
EOF
check() {
  local expected=$1
  shift
  : > invoked
  dash call.sh "$@"
  [[ $(cat invoked) == "$expected" ]] || { echo "Expected $expected, got $(cat invoked)"; exit 1; }
}
touch has-apk upload.apk
check 'apk --allow-untrusted add ./upload.apk' install ./upload.apk
check 'apk --force-overwrite --allow-untrusted add ./upload.apk' install --force-overwrite ./upload.apk
check 'apk add luci-app-test' install luci-app-test
check 'apk add ./upload.apk other' install ./upload.apk other
check 'apk add https://example.org/upload.apk' install https://example.org/upload.apk
check 'apk update' update
check 'apk upgrade ./upload.apk' upgrade ./upload.apk
check 'apk del ./upload.apk' remove ./upload.apk
rm upload.apk
check 'apk add ./upload.apk' install ./upload.apk
rm has-apk
touch upload.apk
check 'opkg install ./upload.apk' install ./upload.apk
echo 'OK local APK upload'
