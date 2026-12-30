# KangWrt 设备清单

按 OpenWrt 设备 ID 去重。分区布局、硬件版本不同的条目分别列出。表中“原有”指迁移前的 KangWrt 配置。

设备来源为 [OpenWRT-CI 配置](https://github.com/VIKINGYFY/OpenWRT-CI/tree/2a135c93df144d1629a4f087e6c2f8dff71af55c/Config)，已对照 [owrt 镜像定义](https://github.com/VIKINGYFY/immortalwrt/tree/b53e8d04d9ec6f6ce3f85029cf42e300c796aae0/target/linux) 检查。X86、AIROHA 使用全部默认配置，清单为本次核对时的快照。IPQ50XX 只在手动选择时构建。

## [X86](configs/X86.config)

| 设备 ID | 状态 |
| --- | --- |
| `generic` | 新增 |

## [ROCKCHIP](configs/ROCKCHIP.config)

| 设备 ID | 状态 |
| --- | --- |
| `ezpro_mrkaio-m68s` | 新增 |
| `friendlyarm_nanopc-t4` | 新增 |
| `friendlyarm_nanopc-t6` | 新增 |
| `friendlyarm_nanopi-m5` | 新增 |
| `friendlyarm_nanopi-r2c` | 新增 |
| `friendlyarm_nanopi-r2c-plus` | 新增 |
| `friendlyarm_nanopi-r2s` | 新增 |
| `friendlyarm_nanopi-r3s` | 新增 |
| `friendlyarm_nanopi-r4s` | 新增 |
| `friendlyarm_nanopi-r4s-enterprise` | 新增 |
| `friendlyarm_nanopi-r4se` | 新增 |
| `friendlyarm_nanopi-r5c` | 新增 |
| `friendlyarm_nanopi-r5s` | 新增 |
| `friendlyarm_nanopi-r6c` | 新增 |
| `friendlyarm_nanopi-r6s` | 新增 |
| `friendlyarm_nanopi-r76s` | 新增 |
| `linkease_easepi-r1` | 新增 |
| `lunzn_fastrhino-r66s` | 新增 |
| `lunzn_fastrhino-r68s` | 新增 |
| `radxa_e20c` | 新增 |
| `radxa_e25` | 新增 |
| `radxa_e52c` | 新增 |
| `xunlong_orangepi-5` | 新增 |
| `xunlong_orangepi-5-plus` | 新增 |
| `xunlong_orangepi-r1-plus` | 新增 |
| `xunlong_orangepi-r1-plus-lts` | 新增 |

## [MEDIATEK-WIFI-YES](configs/MEDIATEK-WIFI-YES.config)

| 设备 ID | 状态 |
| --- | --- |
| `abt_asr3000` | 原有 |
| `airpi_ap3000m` | 原有 |
| `asus_tuf-ax4200` | 原有 |
| `asus_tuf-ax4200q` | 原有 |
| `asus_tuf-ax6000` | 原有 |
| `cetron_ct3003-stock` | 新增 |
| `cetron_ct3003-ubootmod` | 原有 |
| `cmcc_a10-stock` | 原有 |
| `cmcc_a10-ubootmod` | 原有 |
| `cmcc_rax3000m` | 原有 |
| `cmcc_rax3000me` | 原有 |
| `comfast_cf-e393ax` | 原有 |
| `comfast_cf-wr632ax` | 原有 |
| `comfast_cf-wr632ax-ubootmod` | 原有 |
| `comfast_cf-xr186` | 新增 |
| `creatlentem_clt-r30b1` | 原有 |
| `creatlentem_clt-r30b1-112m` | 原有 |
| `cudy_tr3000-v1` | 原有 |
| `cudy_tr3000-v1-256mb` | 新增 |
| `cudy_tr3000-v1-ubootmod` | 原有 |
| `glinet_gl-mt3000` | 原有 |
| `glinet_gl-mt3600be` | 原有 |
| `glinet_gl-mt6000` | 原有 |
| `glinet_gl-x3000` | 原有 |
| `glinet_gl-xe3000` | 原有 |
| `globitel_bt-r320` | 原有 |
| `h3c_magic-nx30-pro-ubootmod` | 新增 |
| `huasifei_wh3000-emmc` | 原有 |
| `huasifei_wh3000-pro-emmc` | 原有 |
| `huasifei_wh3000-pro-nand` | 原有 |
| `imou_hx21` | 原有 |
| `jcg_q30-pro` | 原有 |
| `jdcloud_re-cp-03` | 原有 |
| `konka_komi-a31` | 原有 |
| `netcore_n60` | 原有 |
| `netcore_n60-pro` | 原有 |
| `nokia_ea0326gmp` | 原有 |
| `qihoo_360t7` | 原有 |
| `qihoo_360t7-ubi` | 原有 |
| `ruijie_rg-eg310mg-p` | 新增 |
| `ruijie_rg-x60` | 原有 |
| `ruijie_rg-x60-pro` | 原有 |
| `supergateway_s20l` | 新增 |
| `supergateway_s20m` | 新增 |
| `supergateway_s20p` | 新增 |
| `tenda_be12-pro` | 新增 |
| `tplink_tl-7dr7230-v1` | 原有 |
| `tplink_tl-7dr7230-v2` | 原有 |
| `tplink_tl-7dr7250-v1` | 原有 |
| `tplink_tl-7dr7299-v1` | 新增 |
| `tplink_tl-xdr4288` | 原有 |
| `tplink_tl-xdr6086` | 原有 |
| `tplink_tl-xdr6088` | 原有 |
| `tplink_tl-xtr8488` | 原有 |
| `tplink_wma301-v2` | 新增 |
| `xiaomi_mi-router-ax3000t-stock` | 新增 |
| `xiaomi_mi-router-ax3000t-ubootmod` | 原有 |
| `xiaomi_mi-router-wr30u-stock` | 原有 |
| `xiaomi_mi-router-wr30u-ubootmod` | 原有 |
| `xiaomi_redmi-router-ax6000-stock` | 原有 |
| `xiaomi_redmi-router-ax6000-ubootmod` | 原有 |
| `zyxel_ex5700-telenor` | 原有 |

## [IPQ95XX](configs/IPQ95XX.config)

| 设备 ID | 状态 |
| --- | --- |
| `arista_c-460` | 新增 |
| `askey_sbe1v1k` | 新增 |
| `nokia_beacon-10` | 新增 |
| `xiaomi_be10000` | 新增 |
| `xiaomi_be10000-es` | 新增 |
| `xiaomi_be7000` | 新增 |
| `xiaomi_be7000-es` | 新增 |

## [IPQ807X-WIFI-YES](configs/IPQ807X-WIFI-YES.config)

| 设备 ID | 状态 |
| --- | --- |
| `aliyun_ap8220` | 原有 |
| `arista_c-230` | 新增 |
| `arista_c-260` | 新增 |
| `arista_c-360` | 新增 |
| `dynalink_dl-wrx36` | 原有 |
| `linksys_homewrk` | 原有 |
| `linksys_mx4200v1` | 原有 |
| `linksys_mx4200v2` | 原有 |
| `linksys_mx4300` | 原有 |
| `linksys_mx5300` | 原有 |
| `linksys_mx8500` | 原有 |
| `qnap_301w` | 原有 |
| `redmi_ax6` | 原有 |
| `redmi_ax6-stock` | 原有 |
| `verizon_cr1000a` | 原有 |
| `xiaomi_ax3600` | 原有 |
| `xiaomi_ax3600-stock` | 原有 |
| `xiaomi_ax9000` | 原有 |
| `xiaomi_ax9000-stock` | 原有 |

## [IPQ60XX-WIFI-YES](configs/IPQ60XX-WIFI-YES.config)

| 设备 ID | 状态 |
| --- | --- |
| `anysafe_e1` | 原有 |
| `arista_c-200` | 新增 |
| `cmiot_ax18` | 原有 |
| `dptech_ap3000-2c` | 新增 |
| `glinet_gl-ax1800` | 原有 |
| `glinet_gl-axt1800` | 原有 |
| `jdcloud_re-cs-02` | 原有 |
| `jdcloud_re-cs-07` | 原有 |
| `jdcloud_re-ss-01` | 原有 |
| `link_nn6000-v1` | 原有 |
| `link_nn6000-v2` | 原有 |
| `linksys_mr7350` | 原有 |
| `linksys_mr7500` | 原有 |
| `philips_ly1800` | 原有 |
| `qihoo_360v6` | 原有 |
| `redmi_ax5` | 原有 |
| `redmi_ax5-jdcloud` | 原有 |
| `sy_y6010` | 原有 |
| `xiaomi_ax1800` | 原有 |
| `zn_m2` | 原有 |

## [IPQ53XX](configs/IPQ53XX.config)

| 设备 ID | 状态 |
| --- | --- |
| `jdcloud_re-cs-06` | 新增 |
| `jdcloud_re-cs-08` | 新增 |
| `xiaomi_be3600-pro-wired-p5` | 新增 |
| `xiaomi_be3600-pro-wired-p8` | 新增 |
| `xiaomi_be6500` | 新增 |

## [AIROHA-AN7581](configs/AIROHA-AN7581.config)

| 设备 ID | 状态 |
| --- | --- |
| `airoha_an7581-evb-multievb` | 新增 |
| `fiberhome_an4475-g2` | 新增 |
| `fiberhome_hg5382a` | 新增 |
| `fiberhome_hg5385f-ct` | 新增 |
| `fiberhome_hg5385f-ct-usb-sfp` | 新增 |
| `fiberhome_hg5585f-ct` | 新增 |
| `fiberhome_hg5585f-ct-usb-sfp` | 新增 |
| `fiberhome_hg5585f-cu` | 新增 |
| `fiberhome_hg5585f-cu-usb-sfp` | 新增 |
| `gemtek_w1700k-ubi` | 新增 |
| `gemtek_xg2010g` | 新增 |
| `gemtek_xr1710g-ubi` | 新增 |
| `h3c_hm2004-du` | 新增 |
| `nokia_valyrian` | 新增 |
| `nokia_xg-040g-md-ubi` | 新增 |
| `nokia_xg-040g-md-ubi-usb-sfp` | 新增 |
| `nokia_xg-040g-tf-ubi` | 新增 |
| `quantum_q1000k-ubi` | 新增 |
| `unionman_ung00a` | 新增 |
| `znxt_zn504xg-d` | 新增 |
| `znxt_zn515xg-d` | 新增 |

## [AIROHA-AN7583](configs/AIROHA-AN7583.config)

| 设备 ID | 状态 |
| --- | --- |
| `airoha_an7583-evb-multievb` | 新增 |
| `fiberhome_hg5380a-ubi` | 新增 |
| `fiberhome_hg5580a-ubi` | 新增 |
| `nokia_xg-040g-mf` | 新增 |
| `nokia_xg-040g-mf-ubi` | 新增 |

## [IPQ50XX](configs/IPQ50XX.config)

| 设备 ID | 状态 |
| --- | --- |
| `cmcc_mr3000d-ci` | 新增 |
