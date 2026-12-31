# 07 · 触控板与键盘

| 项 | 值 |
| --- | --- |
| 触控板 | I2C HID `0x347D:0x7853`，控制器 `INTC105E`（`VoodooGPIOMeteorLakeP`），`EventSystem=true` |
| 驱动 | `VoodooI2C 2.9.1` + `VoodooI2CHID 1.0` + `VoodooInput 1.1.7` |
| ACPI | `SSDT-TPIN`（v4）、`SSDT-TPDIAG`、`SSDT-TPDS`、`SSDT-TPGV`、`SSDT-TPRD`、`SSDT-GPI0`、`SSDT-XOSI` |
| 键盘 | `VoodooPS2Controller 2.3.8` |
| 状态 | ✅ 多指手势、压感、双指滚动都正常；唤醒后可恢复 |

## 本机踩过的两个坑

1. **触控板"完全没反应"可能是被快捷键关掉了**：EC 层的触摸板开关（F 键组合）关掉后，驱动链完整、中断 0/s，极易误判成 GPIO 配置坏了。先确认开关再动 SSDT。
2. **I2C HID 设备不实例化时，按两级定位**：① VoodooI2C 有没有发布 nub（`ioreg -l | grep -c VoodooI2C`）；② 有没有 HID 设备实例（`VoodooI2CHID`）。两级都有才是上报问题，缺一级是注入/地址问题。

## 排查要点

- 注入 I2C HID 的 SSDT 时，从机地址必须取自原厂 `_CRS` 的真实解析链（`I2CM(I2CX, BADR, SPED)`，`BADR=TPDB`），不能凭中断号或经验填。
- `kernel` 日志里没有加载失败记录、但 `kmutil showloaded` 里就是没有该 kext，去读 OpenCore 自己的日志（`Misc/Debug` 打开后 ESP 下的 `opencore-*.txt`）。
