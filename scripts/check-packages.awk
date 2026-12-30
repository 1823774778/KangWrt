# 检查 make defconfig 的结果或单份固件 manifest。nftables-json 提供 nftables。
BEGIN {
    packages = "ucode ucode-mod-ubus ucode-mod-uloop ucode-mod-socket ucode-mod-fs ucode-mod-uci ucode-mod-digest"
    packages = packages " kmod-nft-bridge kmod-nft-netdev nftables-json iw tc-tiny luci-base"
    packages = packages " luci-app-package-manager"
    if (ENVIRON["WITH_ZWMESH"] == "true")
        packages = packages " wifiroam luci-app-wifiroam"
    count = split(packages, required, " ")
}
mode == "config" && /^CONFIG_PACKAGE_[^=]+=y$/ {
    sub(/^CONFIG_PACKAGE_/, "")
    sub(/=y$/, "")
    installed[$0] = 1
}
mode == "manifest" && $2 == "-" { installed[$1] = 1 }
END {
    for (i = 1; i <= count; i++)
        if (!(required[i] in installed))
            missing = missing " " required[i]
    for (pkg in installed) {
        if (pkg ~ /^(luci-app-(samba4|wolultra|gecoosac)|samba4-server|gecoosac|wolultra|luci-i18n-(samba4|wolultra|gecoosac)-.+)$/)
            excluded = excluded " " pkg
    }
    if (excluded != "")
        print "::error::" FILENAME " 仍包含已禁用的软件包" excluded
    if (missing != "")
        print "::error::" FILENAME " 缺少必需的软件包" missing
    if (missing != "" || excluded != "")
        exit 1
}
