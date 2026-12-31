# Kext 清单（ESP 实测）

> 由本机 ESP（`MACEFI`）逐个读取 `Info.plist` 导出。二进制不入库，版本仅作对照。

| Kext | 版本 | Bundle ID |
| --- | --- | --- |
| `AMFIPass.kext` | `1.4.1` | `com.dhinakg.AMFIPass` |
| `AirportItlwm.kext` | `2.4.0` | `com.zxystd.AirportItlwm` |
| `AppleMCEReporterDisabler.kext` | `1.2` | `org.xlnc.disabler.MCEReporter` |
| `BlueToolFixup.kext` | `2.7.3` | `as.acidanthera.BlueToolFixup` |
| `BrightnessKeys.kext` | `1.0.4` | `as.acidanthera.BrightnessKeys` |
| `CPUFriend.kext` | `1.3.0` | `org.acidanthera.driver.CPUFriend` |
| `CPUFriendDataProvider.kext` | `1.0.1` | `org.acidanthera.driver.CPUFriendDataProvider` |
| `CpuTopologyRebuild.kext` | `2.1.0` | `org.b00t0x.CpuTopologyRebuild` |
| `CpuTscSync.kext` | `1.1.2` | `org.lvs1974.driver.CpuTscSync` |
| `IntelBTPatcher.kext` | `2.5.4` | `com.zxystd.IntelBTPatcher` |
| `IntelBluetoothFirmware.kext` | `2.5.4` | `com.zxystd.IntelBluetoothFirmware` |
| `Lilu.kext` | `1.7.3` | `as.vit9696.Lilu` |
| `NVMeFix.kext` | `1.1.4` | `org.acidanthera.NVMeFix` |
| `OpenUSB4.kext` | `0.12.0` | `io.github.yuanshuai2017.OpenUSB4` |
| `RestrictEvents.kext` | `1.1.7` | `as.vit9696.RestrictEvents` |
| `SMCBatteryManager.kext` | `1.3.9` | `ru.usrsse2.SMCBatteryManager` |
| `SMCLightSensor.kext` | `1.3.9` | `ru.usrsse2.SMCLightSensor` |
| `SMCProcessor.kext` | `1.3.9` | `as.vit9696.SMCProcessor` |
| `SMCSuperIO.kext` | `1.3.9` | `ru.joedm.SMCSuperIO` |
| `UEFIGraphicsFB.kext` | `1.0.0` | `fish.goldfish64.UEFIGraphicsFB` |
| `USBToolBox.kext` | `1.2.0` | `com.dhinakg.USBToolBox.kext` |
| `UTBDefault.kext` | `1.0` | `com.dhinakg.USBToolBox.injector` |
| `UTBMap.kext` | `1.0` | `com.dhinakg.USBToolBox.map` |
| `VirtualSMC.kext` | `1.3.9` | `as.vit9696.VirtualSMC` |
| `VoodooHDA_BL.kext` | `3.7.0` | `org.voodoo.driver.VoodooHDA` |
| `VoodooI2C.kext` | `2.9.1` | `com.alexandred.VoodooI2C` |
| `VoodooI2CHID.kext` | `1.0` | `com.alexandred.VoodooI2CHID` |
| `VoodooInput.kext` | `1.1.7` | `me.kishorprins.VoodooInput` |
| `VoodooPS2Controller.kext` | `2.3.8` | `as.acidanthera.voodoo.driver.PS2Controller` |

共 29 个 kext（ESP 只保留引导期真正注入的那些）。

## 已从 ESP 移除（移到 `桌面/黑苹果/removed-kexts-20261231/`）

| Kext | 原因 |
| --- | --- |
| `AppleALC 1.9.9` | 音频实际由 `VoodooHDA_BL` 出声，未注入也未加载 |
| `SimpleHDA 1.0.3` | 同上 |
| `WhateverGreen 1.7.2` | 未注入（`-wegoff` 本就关它的显卡修补），未加载 |
| `NullEthernet 1.0.6` | 未注入，`en0` 不存在 |
| `XHCI-unsupported 0.9.2` | 未注入 |
| `XeGfx / XeGfxAccel / XeGfxAGDC / XeGfxDisplay / XeGfxIntelFB / XeNative` | 由 `/Library/Extensions` + `AuxKC` 提供，ESP 副本是安装期残留，重复 |
| `VoodooI2CHID.kext.bak-pre-tops0102-…` | 目录里遗留的备份副本 |
