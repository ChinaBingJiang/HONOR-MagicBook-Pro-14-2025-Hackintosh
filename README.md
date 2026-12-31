# HONOR MagicBook Pro 14 2025 — Hackintosh 全机适配项目

> **macOS Tahoe `26.7.5`（`25G450` / Darwin `25.6.0`）· Intel Core Ultra 5 225H + Arc 130T · Wi-Fi / 蓝牙 / 触控板 / 音频 已通**

- **机型**：HONOR MagicBook Pro 14 2025（**FMB-P**）· SMBIOS `MacBookPro16,2` · OpenCore `REL-108-2026-09-27`（1.0.8）
- **平台**：Intel Core Ultra 5 225H（Arrow Lake-H · **4P + 8E + 2LPE**，14 核，无超线程）· 32 GB · Intel Arc 130T `8086:7D51`
- **屏幕**：eDP OLED `EDO14.55`（`0x148F:0x4179`）`3120×2080` @120 Hz，3:2，14.6"，HiDPI 桌面 `1560×1040`
- **系统**：macOS Tahoe `26.7.5`（`25G450`）x86_64
- **本机专用工具**：[`apps/FMBPManager`](apps/FMBPManager/) —— 移植并适配的 SwiftUI 硬件管家（只读 SMC / IORegistry 监控、14 核实时负载、1T/14T 实测测频、脱敏诊断报告）

---

## 实机截图

![FMBPManager 总览](apps/FMBPManager/assets/screenshot-overview.png)

---

## 硬件支持状态（均为本机实测）

| 子系统 | 设备 / ID | 方案 | 状态 |
| --- | --- | --- | --- |
| 引导 | OpenCore `1.0.8` | `config.plist` + 18 个 ACPI + 5 个 UEFI 驱动；ESP 已瘦身 `66M → 49M`（移出 12 个未注入的 kext，见 [`config/kexts.md`](config/kexts.md)） | ✅ |
| CPU / 调度 | Ultra 5 225H | `CpuTopologyRebuild 2.1.0`（`ctra2=unifypset ctra2_hwp=auto`）+ `CpuTscSync 1.1.2` + `CPUFriend` | ✅ 14 核全识别，P/E/LPE 归位 |
| 显卡 | Arc 130T `8086:7D51` | WTL Intel Gfx 栈：`XeGfx 0.0.44` + `XeGfxAccel/AGDC/Display/IntelFB 0.1/0.5` + `XeNative 0.17` | ✅ Metal 可用（实际统一显存约 9.7 GB，System Information 显示 16 GB 为纯外观注入） |
| 内屏多档分辨率 | EDO14.55 | 尝试 3 条路线（`XeGfxDisplay` 模式表 / Display override / 上游 issue） | ❌ 未实现，见 [docs/display-scaled-desktop-attempts.md](docs/display-scaled-desktop-attempts.md) |
| 音频 | 内建扬声器/耳机 | `VoodooHDA_BL 3.7.0`（`voodoo-layout-id=97`）+ `SimpleHDA 1.0.3`；`AppleALC 1.9.9` 仍注入 | ✅ 出声正常 |
| Wi-Fi | Intel CNVi `8086:7740`（`CNVW@14,3`，Windows 名字是 AX201 一档） | **自编 `AirportItlwm 2.4.0`**：`IOPCIMatch` 加入 `0x77408086`，内嵌 `iwlwifi-bz-b0-hr-b0-100`；`NullEthernet 1.0.6` 占 en0 | ✅ 能连；5/6 GHz 吞吐与唤醒重连未做量化验证 |
| 蓝牙 | USB `8087:0026`（HS10） | **自编 `IntelBluetoothFirmware 2.5.4`**：补入缺失固件 `ibt-0093-4150.sfi`；`IntelBTPatcher 2.5.4` + `BlueToolFixup 2.7.3` + `-ibtcompatbeta` | ✅ 控制器起来了，A2DP / BLE 设备可配 |
| 触控板 / 键盘 | I2C HID `0x347D:0x7853` + `INTC105E` | `VoodooI2C 2.9.1` + `VoodooI2CHID` + `VoodooInput` + `SSDT-TPIN`；`VoodooPS2Controller 2.3.8` 管键盘 | ✅ 多指手势 / 压感可用 |
| USB | 12 个 HS + 2 个 SS | `USBToolBox` + `UTBMap`（HS10 蓝牙 internal）+ `XHCI-unsupported` | ✅ |
| 电池 / 电源 | 设计 5885 mAh / 60 W 适配器 | `VirtualSMC 1.3.9` + `SMCBatteryManager` / `SMCProcessor` / `SMCSuperIO` / `SMCLightSensor` | ✅ 电量/健康度/循环数正常 |
| 环境光 / 亮度 | `SSDT-ALS0` + `SSDT-PNLF` | `SMCLightSensor` + `BrightnessKeys` | ✅ 亮度键可用 |
| USB4 / 雷电 | 双 Type-C | 注入 `OpenUSB4 0.12.0` | ⚠️ 仅注入，未做隧道速率实测 |
| AppleVTD | — | 需关闭（`DisableIoMapper` / `dart=0`） | ⚠️ 开启即无法进系统 |
| 摄像头 | FHD Camera（USB） | 原生 | ✅ |

---

## 顶层目录

| 目录 / 文件 | 说明 |
| --- | --- |
| `components/` | 11 个硬件/系统模块的说明与关键配置（按子系统拆开） |
| `config/config-install.redacted.plist` | **安装用**配置（启用 `UEFIGraphicsFB` 固件帧缓冲、去掉显卡栈 boot-arg），脱敏 |
| `config/config-gpu.redacted.plist` | **显卡装好后**的日常配置，脱敏 |
| `config/switch-config.sh` | `install` / `gpu` / `status` 一键切换，见 [`config/README.md`](config/README.md) |
| `apps/FMBPManager/` | 本机专用硬件管家完整源码 + 构建脚本 + 图标 |
| `docs/` | 四条主线的排查记录：内屏多档分辨率、Wi-Fi、蓝牙固件、管家移植 |

---

## 关键 `boot-args`

```
keepsyms=1 debug=0x100 -amfipassbeta amfi_get_out_of_my_way=0x1 amfi=0x80
ipc_control_port_options=0 gfxrst=4 msgbuf=33554432 xegfxaccelboot=1 nmxintel
-wegoff -lilubetaall -ibtcompatbeta -cpufbeta -cputsbeta
ctra2=unifypset ctra2_hwp=auto dart=0 -xedisp=1 itlwm_cc=CN
voodoo-layout-id=97 itlwm_he=1 -xeintelfbhidpi -btlfxboardid -v
```

---

## 已知问题 / 未完成

1. **内屏只有 1 个显示模式**（`1560×1040@120`），无法在系统设置里选 1872×1248 等 scaled 桌面。已排除显示器 override 单独生效、布尔开关式驱动补丁；上游 issue：<https://github.com/watchthelight-labs/WTLIntelGfx/issues/64>。
2. **不要升级到上游最新显卡栈**：本机实测换新版后卡开机循环（`XeGfx` 加载后不返回），已回滚到当前版本组合。回滚必须整份替换 `AuxKC`，见 [docs/display-scaled-desktop-attempts.md](docs/display-scaled-desktop-attempts.md)。
3. **AppleVTD 不可开**：`DisableIoMapper=true` + `dart=0` 是当前唯一能进系统的组合。
4. Wi-Fi 的 5/6 GHz 吞吐、睡眠唤醒后重连未做量化测试。
5. `BlueToolFixup 2.7.3` 与 `IntelBTPatcher 2.5.4` 同时存在，当前可用；若蓝牙再出问题，先怀疑二者叠加。
6. 安装用配置尚未做一次真机全新安装验证（只按本机驱动栈推导）。

---

## 致谢

- [`change-48/HONOR-MagicBook-Art-14-2025-Hackintosh`](https://github.com/change-48/HONOR-MagicBook-Art-14-2025-Hackintosh)：本仓库的目录结构与 `FMBPManager` 前身（`Art14Manager`）
- [`yuanshuai2017/H3C-MegaBook-Hackintosh`](https://github.com/yuanshuai2017/H3C-MegaBook-Hackintosh)：同平台（Lunar Lake / Arrow Lake）的工程化参考与 `OpenUSB4`
- [`labs.watchthelight.org/WTLIntelGfx`](https://labs.watchthelight.org/WTLIntelGfx/)：Xe 系列显卡栈
- `zxystd`（AirportItlwm / IntelBluetoothFirmware）、`lshbluesky`（Intel 蓝牙 kext 维护 fork）、`Eric`（AirportItlwm Tahoe 分支）、`laobamac`（SimpleHDA）、`acidanthera`（Lilu / VirtualSMC / WhateverGreen / AppleALC）

## 免责声明

仓库中的配置与二进制均来自本机实机验证，**不含任何序列号 / MLB / UUID / ROM**。刷写 EFI 前请自备可启动 U 盘与回滚方案；照搬造成的任何后果自负。
