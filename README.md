# KangWrt

面向京东云亚瑟、雅典娜和 360T7 的 OpenWrt 云编译固件。京东云机型重点保证无线回程（WDS 与 802.11s mesh）所需的驱动支持；360T7 为 MTK Filogic 构建，同时产出 U-Boot FIP 和 preloader。三个机型都内置中继 AP 模式、maofan 主题、Lucky 和 Wi-Fi 漫游组网等常用插件。

## 特点

- **源码**：[LiBwrt/LibWrt](https://github.com/LiBwrt/LibWrt) 的 `25.12-nss` 分支，内核 6.12。
- **无线驱动**：ath11k 开启 NSS 无线卸载。这套源码带有 WDS 卸载补丁，并开启了 mesh 卸载。
- **NSS 固件 11.4**：11.4 是最后一个接受 802.11s mesh 接口的版本，更高的版本会拒绝创建 mesh 接口。
- **硬件加速**：无线转发交给 NSS 处理，包括无线卸载和 ECM 转发加速，开机后自动启动。
- **BBR**：默认的 TCP 拥塞控制算法是 BBR。它只对路由器自己收发的连接起作用，例如路由器上的下载和代理；经过路由器转发的连接由两端的设备决定。
- **中继 AP 模式**：来自 `luci-app-router-tool`。登录后进入「状态 → 概览」，页面里有「中继AP模式」开关。
- **maofan 主题**：默认界面主题，附带首页仪表盘。
- **eMMC 健康检测**：来自 `luci-app-emmc-health`，在「服务 → eMMC健康检测」查看品牌、容量、寿命估算和 Pre EOL 状态；已预装 `mmc-utils`。
- **MediaTek 360T7**：独立工作流 `KangWrt-MediaTek`，构建 `sysupgrade.itb`，并同时产出 `bl31-uboot.fip` 和 `preloader.bin`。
- **Lucky**：内置 `lucky` 和 `luci-app-lucky`，提供端口转发、DDNS、反向代理和内网穿透。
- **Wi-Fi 漫游组网**：内置 `wifiroam` 和 `luci-app-wifiroam`（源码来自 [1823774778/zwmesh](https://github.com/1823774778/zwmesh)），支持 802.11k/v/r 漫游、拓扑可视化、无线回程和访客网络。

## 支持机型

| 机型 | 设备名 | 说明 |
| --- | --- | --- |
| 京东云亚瑟 | `jdcloud_re-ss-01` | 无线全部由 SoC 内置，固件不含 PCI 无线驱动 |
| 京东云雅典娜 | `jdcloud_re-cs-02` | 带 QCN9074 固件和指示灯控制 |
| 360T7 | `qihoo_360t7` | MT7981B，MTK Filogic，构建同时产出 U-Boot FIP 和 preloader |

京东云两个机型在同一次编译中一起生成；360T7 由 `KangWrt-MediaTek` 工作流单独构建。

## 默认设置

| 项目 | 默认值 |
| --- | --- |
| 管理地址 | `192.168.10.1` |
| 主机名 | `KangWrt` |
| 登录密码 | 无，首次登录后请立即设置 |
| Wi-Fi 名称 | `KangWrt` |
| Wi-Fi 密码 | `12345678`（WPA2），请首次登录后修改 |
| 界面语言 | 简体中文 |
| 默认主题 | maofan |
| 软件包格式 | apk |
| 硬件加速（NSS） | 开启 |
| TCP 拥塞控制 | BBR |
| 防火墙的流量卸载开关 | 关闭，加速由 NSS 负责 |

表中的「硬件加速（NSS）」和「防火墙的流量卸载开关」仅针对京东云机型，360T7 不适用。

## 编译

1. 京东云机型：进入 **Actions**，选择左侧的 **KangWrt-Qualcomm**，点击 **Run workflow**。
2. 360T7：选择左侧的 **KangWrt-MediaTek**，点击 **Run workflow**。是否发布到 Releases 可以在运行前选择。
3. 自动构建：**KangWrt-Daily** 每天北京时间 04:00（UTC 20:00）自动触发上面两个工作流，分别构建高通（亚瑟 / 雅典娜）和 MTK（360T7）的全部机型并发布；也可以在 Actions 里手动点击 Run workflow 立即执行。
4. 编译大约需要 1 到 2 小时。完成后在 **Releases** 下载最新一次构建；未发布时在本次运行的 Artifact 中下载，保留 7 天。

每次构建都会创建一个新的 Release，名称和标签带构建时间（精确到秒）：

- 京东云：名称形如 `KangWrt-Qualcomm_2026-12-11_13:27:52`，标签形如 `KangWrt-Qualcomm-2026-12-11_13-27-52`
- 360T7：名称形如 `KangWrt-MediaTek_2026-12-11_13:27:52`，标签形如 `KangWrt-MediaTek-2026-12-11_13-27-52`

git 标签不允许 `:`，所以标签里的时间用 `-` 连接；发布名称和资产文件名使用 `2026-12-11_13:27:52` 格式。

后续新增平台沿用同样的命名规则，例如 x86 使用 `KangWrt-x86`。

京东云发布资产（4 个）：

- `kangwrt-qualcommax-ipq60xx-jdcloud_re-ss-01-squashfs-factory-2026-12-11_13:27:52.bin`
- `kangwrt-qualcommax-ipq60xx-jdcloud_re-ss-01-squashfs-sysupgrade-2026-12-11_13:27:52.bin`
- `kangwrt-qualcommax-ipq60xx-jdcloud_re-cs-02-squashfs-factory-2026-12-11_13:27:52.bin`
- `kangwrt-qualcommax-ipq60xx-jdcloud_re-cs-02-squashfs-sysupgrade-2026-12-11_13:27:52.bin`

360T7 发布资产（3 个）：

- `kangwrt-mediatek-filogic-qihoo_360t7-squashfs-sysupgrade-2026-12-11_13:27:52.itb`
- `kangwrt-mediatek-filogic-qihoo_360t7-bl31-uboot-2026-12-11_13:27:52.fip`
- `kangwrt-mediatek-filogic-qihoo_360t7-preloader-2026-12-11_13:27:52.bin`

超过 7 天的旧 Release 由 **Cleanup Releases** 工作流每周自动删除，最新一次构建始终保留。

固件文件名中含 `jdcloud_re-ss-01` 的是亚瑟，含 `jdcloud_re-cs-02` 的是雅典娜。

## 切换中继 AP 模式

1. 用网线把路由器接到上级路由器的 LAN 口。
2. 在「状态 → 概览」打开「中继AP模式」并应用。
3. 路由器会从上级路由器获取一个新的管理地址，断开页面后请用新地址重新登录。

## 确认加速和 BBR 已生效

刷机后用 SSH 登录路由器，执行下面的命令。

| 检查项 | 命令 | 生效时的输出 |
| --- | --- | --- |
| BBR | `sysctl net.ipv4.tcp_congestion_control` | `net.ipv4.tcp_congestion_control = bbr` |
| 转发加速（ECM）已加载 | `ls /sys/module/ecm` | 列出 `parameters` 等目录，没有报错 |
| 加速走的是 NSS | `ls /sys/kernel/debug/ecm/ecm_nss_ipv4` | 列出一批文件，没有报错 |

## 自定义

| 想改什么 | 改哪里 |
| --- | --- |
| 预装的插件 | `configs/General.config`，把对应的 `=n` 改成 `=y` |
| 关闭 BBR | `configs/General.config`，把 `CONFIG_PACKAGE_kmod-tcp-bbr` 改成 `=n`，关闭后默认算法是 cubic |
| 机型和无线相关的编译选项 | `configs/JDCloud.config` |
| 管理地址、主机名、Wi-Fi 名称和密码 | `scripts/kangwrt.sh` 开头的默认值 |
| 并入固件的配置文件 | `files/` 目录，目录结构对应路由器的根目录 |
| 固件源码和分支 | `.github/workflows/KangWrt-Qualcomm.yml` |

`scripts/kangwrt.sh` 开头的默认值也可以用环境变量覆盖，变量名都以 `KANGWRT_` 开头。

## 目录结构

```
KangWrt
├── .github/workflows/
│   ├── KangWrt-Qualcomm.yml # 京东云（Qualcomm）构建入口，手动触发
│   ├── KangWrt-MediaTek.yml # 360T7（MediaTek）构建入口，手动触发
│   ├── Build-OpenWrt.yml    # 公用编译流程：拉取源码、定制、编译、发布
│   └── Cleanup-Releases.yml # 每周清理超过 7 天的旧发布
├── configs/
│   ├── General.config       # 通用配置
│   ├── JDCloud.config       # 京东云机型配置
│   └── 360T7.config         # 360T7 机型配置
├── files/
│   ├── etc/rc.d/S26qca-nss-ecm          # 开机启动 NSS ECM
│   └── etc/uci-defaults/99-kangwrt-theme # 首次启动时启用 maofan 主题
├── scripts/kangwrt.sh       # 定制脚本
├── LICENSE
└── README.md
```

## 已知事项

- **中继 AP 模式的插件来自另一套源码**：`luci-app-router-tool` 取自 [VIKINGYFY/immortalwrt](https://github.com/VIKINGYFY/immortalwrt)，编译时自动拉取。它针对 LuCI 的 4 个补丁已在 LuCI 25.12 上试打过，可以应用。
- **防火墙的流量卸载开关是关闭的（京东云机型）**：`luci-app-router-tool` 出厂时会为高通平台打开防火墙的流量卸载开关。LiBwrt 的加速由 NSS 负责，所以 KangWrt 去掉了这项预设。在「网络 → 防火墙」里看到流量卸载没有勾选是正常的。
- **360T7 的 U-Boot 产物**：`bl31-uboot.fip` 和 `preloader.bin` 是 `qihoo_360t7`（非 `-ubi`）布局的引导文件，刷机前请确认分区布局，二者不能混刷；360T7 只有 `sysupgrade.itb`，没有 factory 固件。
- **雅典娜的 Wi-Fi 固件**：使用 DD-WRT 版 `ath11k-firmware-ipq6018-ddwrt` 和 `ath11k-firmware-qcn9074-ddwrt`，用于修复 5.8G 不可用和 5.2G 达不到 2400Mbps 的问题。默认把内置 5G 设为 5.8G（信道 149 / 80MHz），QCN9074 设为 5.2G（信道 44 / 160MHz）；5.8G 是内置 2x2，最高 1200Mbps，2400Mbps 是 5.2G QCN9074 的 4x4 速率，需要 4x4/160MHz 客户端才能看到。界面里的「速率」是无客户端时的当前速率，不代表射频上限。
- **Wi-Fi 信道**：亚瑟的 5G 固定 5.8G（信道 149 / 80MHz）；雅典娜内置 5G 固定 149 / 80MHz，QCN9074 固定 44 / 160MHz；2.4G 仍由系统自动选择。

## 来源与许可

本仓库的脚本基于以下项目整理：

- 编译流程和脚本框架来自 [laipeng668/openwrt-ci-roc](https://github.com/laipeng668/openwrt-ci-roc)（MIT License，Copyright (c) 2019-2020 P3TERX）。
- 固件源码为 [LiBwrt/LibWrt](https://github.com/LiBwrt/LibWrt)。
- `luci-app-router-tool` 和 `luci-app-athena-led` 来自 [VIKINGYFY/immortalwrt](https://github.com/VIKINGYFY/immortalwrt)（GPL-2.0-only）。
- 主题来自 [huladabang/luci-theme-maofan](https://github.com/huladabang/luci-theme-maofan)（Apache-2.0）。
- `luci-app-emmc-health` 来自 [adminchenyu/eMMC-Health](https://github.com/adminchenyu/eMMC-Health)（GPL-3.0-only）。
- `lucky` / `luci-app-lucky` 来自 [sirpdboy/luci-app-lucky](https://github.com/sirpdboy/luci-app-lucky)，Lucky 本体来自 [gdy666/lucky](https://github.com/gdy666/lucky)（GPL-3.0-only）。
- `wifiroam` / `luci-app-wifiroam` 来自 [1823774778/zwmesh](https://github.com/1823774778/zwmesh)（GPL-2.0-or-later）。
- 雅典娜的 DD-WRT 版 ath11k 固件来自 [rothdren-lion/gwrt-immortalwrt](https://github.com/rothdren-lion/gwrt-immortalwrt)。
- 机型配置参考了 [ZqinKing/wrt_release](https://github.com/ZqinKing/wrt_release) 和 [breeze303/openwrt-ci](https://github.com/breeze303/openwrt-ci)。

本仓库的脚本以 MIT License 发布，见 [LICENSE](LICENSE)。固件中的各个组件沿用它们各自的许可证。

## 免责声明

本固件仅供学习和个人使用，禁止用于商业用途。使用本固件造成的任何损失由使用者自行承担，请遵守当地法律法规。
