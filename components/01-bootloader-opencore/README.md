# 01 · Bootloader（OpenCore）

- **版本**：`REL-108-2026-09-27`（1.0.8），`NVram` 内 `4D1FDA02-…:opencore-version` 可查
- **配置**：本仓库 [`config/config.redacted.plist`](../../config/config.redacted.plist)（序列号 / MLB / UUID / ROM 已置零，直接可用但请自行生成三码）
- **驱动**：`OpenRuntime.efi`、`HfsPlus.efi`、`OpenCanopy.efi`、`ResetNvramEntry.efi`、`apfs_aligned.efi`
- **工具**：`OpenShell.efi`
- **ACPI（18 份）**：`DSDT.aml`、`SSDT-ALS0`、`SSDT-EC`、`SSDT-GPI0`、`SSDT-MCHC`、`SSDT-PLUG-ALT`、`SSDT-PNLF`、`SSDT-RMNE`、`SSDT-RTCAWAC`、`SSDT-SBUS`、`SSDT-TPDIAG`、`SSDT-TPDS`、`SSDT-TPGV`、`SSDT-TPIN`、`SSDT-TPRD`、`SSDT-USBX`、`SSDT-XOSI`

## Booter Quirks（当前生效）

| Quirk | 值 | 备注 |
| --- | --- | --- |
| `AvoidRuntimeDefrag` | true | |
| `EnableSafeModeSlide` | true | |
| `FixupAppleEfiImages` | true | Tahoe 必需 |
| `ProvideCustomSlide` | true | |
| `RebuildAppleMemoryMap` | true | |
| `SetupVirtualMap` | true | |
| `SyncRuntimePermissions` | true | |
| 其余 `DevirtualiseMmio` / `ProtectMemoryRegions` / `ProtectUefiServices` / `DisableIoMapper` 类 | 见 config | `dart=0` 与 `DisableIoMapper=true` 是本机能进系统的唯一组合，**AppleVTD 不可开** |

## 排查要点

- 改显卡 / 换 kext 前先整份备份 `AuxKC` 与 `L/E`，否则回滚极容易变砖（见 [`docs/display-scaled-desktop-attempts.md`](../../docs/display-scaled-desktop-attempts.md)）。
- 本机 ESP 卷名 `MACEFI`（`diskutil list` 里是 `EFI MACEFI`），`diskutil mount <diskN sM>` 后可读写。
