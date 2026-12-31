# Wi-Fi：`8086:7740`（Intel CNVi）自编 AirportItlwm 全记录

## 一句话结论

本机网卡是 **Intel CNVi `8086:7740`**（`CNVW@14,3`，子系统 `8086:0074`，rev `0x464`，`cnv-id 0x80930`，`rfid 0x10A100`），按 AX201 / Wi-Fi 6 160MHz 一档处理，需要 `iwlwifi-bz-b0-hr-b0-100` 固件。上游 `AirportItlwm 2.4.0` 匹配表里没有这个 ID，**必须自己补一条再编**。

## 为什么"伪装成 7e40"行不通

Art 14 那份配置里 `8086:7e40` 是 AX211 CNVi 的 ID（伪装给 AX201 用）。本机是 `7740`：ID 不同、固件族也不同（本机要 `bz`，不是 `HR/so`）。改 `DeviceProperties` 的 `model` 字符串只改显示名字，对匹配毫无作用 —— `AirportItlwm` 是按 `IOPCIMatch` 匹配 PCI ID 的。

## 改了什么

1. `AirportItlwm/Info.plist` 的 `IOPCIMatch` 追加 `0x77408086`（条目 89 → 90）；
2. 确认源码本来就支持 `7740`：`ItlIwxDevice.cpp:262`、`iwx_be_config.h:13` 都有该 ID；
3. 确认源码树内嵌固件 `iwlwifi-bz-b0-hr-b0-100.ucode`。

## 构建步骤（Tahoe）

```bash
# 1. 补 MacKernelSDK（网络抖动时用 codeload tarball，提交 3f750085caa17ec3a7880f11c11bf4f48cd6a164）
# 2. 暴露 MSI-X 声明，否则 Tahoe SDK 下编不过
python3 scripts/prepare_tahoe_sdk.py
# 3. 构建
bash scripts/build.sh
# 产物：build/Debug/Tahoe/AirportItlwm.kext（约 26 MB，99 个 IOPCIMatch，含 7740）
```

## 装机与验收

```bash
diskutil mount disk0s1        # 卷名 MACEFI
rsync -a --delete /path/to/AirportItlwm.kext /Volumes/MACEFI/EFI/OC/Kexts/
# 重启后
networksetup -listallhardwareports     # 应出现 en1 = Wi-Fi
kmutil showloaded --list-only | grep -i itlwm
```

验收：能扫到 SSID、能连、`system_profiler SPAirPortDataType` 有 PHY/信道/Tx 速率；`NullEthernet` 占 `en0` 供 App Store / iCloud 判断"有网卡"。

## 已排除的现成包

| 包 | 结果 |
| --- | --- |
| `laobamac 2.4.0` | 不含 `7740` |
| `ForbiddenItlwm 0.8.0` | 不含 `7740` |
| `kgp 2.1.0` | 不含 `7740` + `bz` 固件 |

## 待验证

- 5/6 GHz 吞吐（当前 `itlwm_he=1`，`itlwm_cc=CN`）
- 睡眠唤醒后自动重连
