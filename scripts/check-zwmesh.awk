# 检查 make defconfig 的结果或单份固件 manifest。nftables-json 提供 nftables。
BEGIN {
    packages = "ucode ucode-mod-ubus ucode-mod-uloop ucode-mod-socket ucode-mod-fs ucode-mod-uci ucode-mod-digest"
    packages = packages " kmod-nft-bridge kmod-nft-netdev nftables-json iw tc-tiny luci-base"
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
    if (missing != "") {
        print "::error::" FILENAME " 缺少 zwmesh 运行依赖" missing
        exit 1
    }
}
