# KangWrt

KangWrt 使用 [VIKINGYFY/immortalwrt 的 owrt 分支](https://github.com/VIKINGYFY/immortalwrt/tree/owrt) 编译。所有平台共用 [Build-OpenWrt](.github/workflows/Build-OpenWrt.yml)，每个平台一次编译多个设备，每组单独发布。

## 支持的设备

[完整设备清单](DEVICES.md) 标出了原有和新增的设备 ID。按本次核对的源码，定时构建覆盖 9 组、166 个设备配置，另有 1 个手动测试配置。X86 和两个 AIROHA 平台跟随源码的全部默认配置，数量可能随上游更新而变化。

| 发布分组 | 目标 | 原有 | 新增 | 合计 |
| --- | --- | ---: | ---: | ---: |
| [X86](configs/X86.config) | x86/64 | 0 | 1 | 1 |
| [ROCKCHIP](configs/ROCKCHIP.config) | rockchip/armv8 | 0 | 26 | 26 |
| [MEDIATEK-WIFI-YES](configs/MEDIATEK-WIFI-YES.config) | mediatek/filogic | 50 | 12 | 62 |
| [IPQ95XX](configs/IPQ95XX.config) | qualcommbe/ipq95xx | 0 | 7 | 7 |
| [IPQ807X-WIFI-YES](configs/IPQ807X-WIFI-YES.config) | qualcommax/ipq807x | 16 | 3 | 19 |
| [IPQ60XX-WIFI-YES](configs/IPQ60XX-WIFI-YES.config) | qualcommax/ipq60xx | 18 | 2 | 20 |
| [IPQ53XX](configs/IPQ53XX.config) | qualcommbe/ipq53xx | 0 | 5 | 5 |
| [AIROHA-AN7581](configs/AIROHA-AN7581.config) | airoha/an7581 | 0 | 21 | 21 |
| [AIROHA-AN7583](configs/AIROHA-AN7583.config) | airoha/an7583 | 0 | 5 | 5 |
| [IPQ50XX](configs/IPQ50XX.config) | qualcommax/ipq50xx | 0 | 1 | 1 |

IPQ50XX 对应上游的 TEST 配置，仅编译 CMCC MR3000D-CI。IPQ60XX、IPQ807X 和 MediaTek 只运行 WIFI-YES。京东云 RE-CS-07、锐捷 RG-EG310MG-P 和 Supergateway S20M 这三款有线设备并入相应平台，驱动由设备定义决定，不额外运行 WIFI-NO。

## 构建和下载

- **KangWrt-Daily** 每周日北京时间 04:00 运行。手动运行时，选择 all 编译全部九个常规分组，或选择单个平台。IPQ50XX 需要单独选择。
- **KangWrt-Qualcomm** 可单选或一起编译 IPQ53XX、IPQ60XX、IPQ807X、IPQ95XX。**KangWrt-MediaTek** 单独编译 Filogic。
- 选中 `config_only` 后只生成并检查最终配置。关闭 `publish_release` 后仅上传 Actions Artifact，保留 7 天。
- [Releases](https://github.com/1823774778/KangWrt/releases) 按平台分组，标题与标签相同，例如 `MEDIATEK-WIFI-YES-VIKINGYFY-owrt-26.12.30-04.46.02`。时间取北京时间的构建开始时间，各组独立完成，页面顺序可能不同。
- 附件包括固件、源码产生的引导文件、配置、软件包清单和 `SHA256SUMS.txt`。上传到草稿后逐个核对 SHA256，确认完整再发布。请按设备 ID、硬件版本和分区布局选择镜像。360T7 和 360T7 UBI 的引导文件不能混用。
- **自动清理** 在 main 首次定时构建时按平台执行。新固件上传到草稿且所有附件 SHA256 校验通过后，立即删除同平台标签时间早于本次构建的全部正式版和对应 Tag（含上一个最新版），随后公开新固件。清理失败会告警并继续发布。手动构建和重跑跳过此步骤。草稿、预发布、旧版命名和其他平台均跳过。
- **Cleanup Releases** 在首次定时构建全部成功后立即清理 Actions 历史记录。手动清理仅限 main，默认仅预览，取消勾选 `dry_run` 才会删除。手动清理同时处理固件，每个已知分组按标签时间保留最新正式版，旧版 KangWrt 标签独立分组，跳过草稿、预发布及不匹配的标签。若仍有构建排队或运行则跳过本次工作流清理。
- [历史记录清理脚本](scripts/cleanup.py) 仅清理 main 上本项目构建与清理工作流已结束的旧运行记录（含相应日志和附件），不删除工作流文件。按工作流和触发方式各保留最新一次及最近一次成功记录，另外保护本次清理和触发它的构建。Artifact 仍按原设置保留最多 7 天。

## 默认设置和迁移说明

管理地址为 `192.168.10.1`，主机名和无线名称前缀为 `KangWrt`。首次登录请立即设置管理密码，并修改默认无线密钥 `12345678`。设备的无线名称可能附带频段后缀。

- 保留 maofan 主题、Lucky、eMMC 健康检测、SFTP、亚瑟和雅典娜的首次启动信道设置。配置了只读 Actions Secret `ZW_MESH_TOKEN` 时加入私有 zwmesh 漫游插件，未配置时工作流提示并跳过该插件。
- 所有平台（包括 IPQ50XX）均预装 zwmesh r86 的运行依赖，支持后续手动安装。编译前检查最终配置，打包前逐份核对软件包清单，缺少依赖时停止发布。插件版本仍由 zwmesh 的 main 分支决定。
- 在支持的机型上，可将 LAN 口连接上级路由器，在 LuCI 的「状态 → 概览」启用中继 AP 模式。应用后请从上级路由器查询新的管理地址。
- 旧版 LiBwrt 25.12-nss 的 NSS、ECM 和无线补丁不再套用。内核、无线驱动、硬件加速和插件兼容性以 owrt 源码及实际设备为准。跨源码升级前请备份配置并确认设备支持的刷写方式。

## 手动安装 APK

在 LuCI「系统 → 软件包 → 上传软件包」中选择可信来源的 APK，核对文件和 SHA256 后确认安装。仅在安装单个本地上传的 APK 时使用 `--allow-untrusted`，该次事务会放宽签名校验，仍会检查依赖。在线安装、刷新软件源和升级沿用原有签名策略。

所有平台默认不再预装 Samba4、WOL Ultra 和 GecoosAC。

## 构建流程与自定义

1. 工作流拉取 owrt，按源码、分支、平台和子平台恢复编译缓存，更新 feeds。
2. `scripts/Packages.sh`、`scripts/kangwrt.sh` 和 `scripts/Handles.sh` 准备软件包。平台配置和 [General.config](configs/General.config) 合并后，由 `scripts/Settings.sh` 写入默认设置。IPQ50XX 自带完整测试配置。
3. `make defconfig` 后检查平台和设备选项，执行 clean、download 和多线程编译，失败时单线程输出详细日志。编译报告作为独立 Artifact 保存。
4. `scripts/package-firmware.sh` 整理镜像，`scripts/release.sh` 校验并发布。可用 `bash tests/firmware.sh` 离线测试打包、模拟发布和清理规则。

## 来源与许可

平台配置、编译流程及辅助脚本改编自 [VIKINGYFY/OpenWRT-CI](https://github.com/VIKINGYFY/OpenWRT-CI/tree/2a135c93df144d1629a4f087e6c2f8dff71af55c)，见 [MIT 许可](LICENSE-VIKINGYFY)。KangWrt 定制脚本沿用 [laipeng668/openwrt-ci-roc](https://github.com/laipeng668/openwrt-ci-roc) 的部分实现，见 [LICENSE](LICENSE)。各软件包遵循各自的许可。
