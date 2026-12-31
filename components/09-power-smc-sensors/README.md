# 09 · 电源 / SMC / 传感器

| 项 | 值 |
| --- | --- |
| 驱动 | `VirtualSMC 1.3.9` + `SMCBatteryManager 1.3.9` + `SMCProcessor 1.3.9` + `SMCSuperIO 1.3.9` + `SMCLightSensor 1.3.9` |
| ACPI | `SSDT-EC`、`SSDT-RMNE`、`SSDT-PLUG-ALT`、`SSDT-SBUS`、`SSDT-MCHC`、`SSDT-ALS0`、`SSDT-USBX` |
| 电池 | 设计 5885 mAh，当前健康度约 92%，循环 63 |
| 适配器 | 60 W，`17.63 V` |
| SMC 键 | 131 个可用（`#KEY`、`TC0P/TC0D`、`TC1C…TCGC`、`TG0P/TG0D`、`TB0T`、`PCPR/PCTR/PC0R`、`FNum/F0Ac`） |
| pmset | `lowpowermode=0`、`hibernatemode=3`、`displaysleep=2`、`sleep=1` |

## 状态

- ✅ 电量、健康度、循环数、温度、功耗、风扇键查询全部正常（`FNum=0`，本机无风扇键）
- ⚠️ **S3 不存在**，睡眠走 S0 低功耗待机；唤醒表现随显卡/网卡驱动版本变化，升级显卡栈前先验唤醒。

## 排查要点

- 读 SMC 只需要非 root 的 `IOServiceOpen(AppleSMC, …)`，`FMBPManager` 就是这么读的；不要为此装需要激活的第三方工具。
