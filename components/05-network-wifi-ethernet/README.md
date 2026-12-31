# 05 · 网络与无线（Wi-Fi / 以太网）

## Wi-Fi

| 项 | 值 |
| --- | --- |
| 设备 | Intel CNVi 板载，PCI **`8086:7740`**，`CNVW@14,3`，子系统 `8086:0074`，rev `0x464` |
| 命名 | Windows / Linux 侧按 **AX201 / Wi-Fi 6 160MHz** 一档处理（`cnv-id 0x80930`，`rfid 0x10A100`） |
| 固件 | 需要 `iwlwifi-bz-b0-hr-b0-100.ucode` |
| 驱动 | **自编 `AirportItlwm 2.4.0`**（`com.zxystd.AirportItlwm`），接口 `en1` |
| 以太网 | `NullEthernet 1.0.6`（`en0`，满足 App Store / iCloud 的网卡存在性判断） |
| 状态 | ✅ 可连；Wi-Fi 开关、信道、Tx 速率在系统信息里可读 |

### 关键改动（为什么必须自编）

1. 上游 `AirportItlwm 2.4.0` 的 `IOPCIMatch` 里**没有** `0x77408086`，本机 PCI ID 不被匹配 → 驱动装了也不接管。给 `AirportItlwm/Info.plist` 的 `IOPCIMatch` 追加 `0x77408086`（条目 89 → 90）。
2. 固件：源码树里已内嵌 `iwlwifi-bz-b0-hr-b0-100.ucode`，无需外挂。
3. 构建：需要补 `MacKernelSDK`，并跑 `scripts/prepare_tahoe_sdk.py`（暴露 MSI-X 声明），否则 Tahoe 上编不过。

### 已排除

- 伪装成 `8086:7e40`（Art 14 用的 AX211 CNVi）对本机 `7740` **没有任何意义**，ID 不同、固件族也不同。
- `laobamac 2.4.0` / `ForbiddenItlwm 0.8.0` / `kgp 2.1.0` 三套现成包都不含 `7740` + `bz` 固件。

详见 [`docs/wifi-8086-7740-airportitlwm.md`](../../docs/wifi-8086-7740-airportitlwm.md)。

## 待验证

- 5/6 GHz 实际吞吐（`-xeintelfbhidpi` 之外的 `itlwm_he=1` 已开）
- 睡眠唤醒后的自动重连
