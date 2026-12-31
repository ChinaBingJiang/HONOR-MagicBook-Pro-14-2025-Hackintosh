# 11 · 摄像头 / NPU / 存储 / 其它

| 项 | 值 |
| --- | --- |
| 摄像头 | `FHD Camera`（USB UVC，原生驱动） |
| 存储 | NVMe `CT500P2SSD8` 500 GB，PCIe 8.0 GT/s ×4，`NVMeFix 1.1.4`，SMART 已验证，TRIM 开 |
| NPU / ISH | 未接管（黑苹果侧无驱动），不影响日常使用 |
| 其它 kext | `RestrictEvents 1.1.7`、`AMFIPass 1.4.1`、`AppleMCEReporterDisabler`、`BrightnessKeys`、`Lilu 1.7.3` |
| LaunchDaemons | `org.xenative.stride`（显卡 stride 守护）、`com.baidu.baiduService`（第三方，非系统必需） |

## 说明

- `RestrictEvents` 用来消掉"内存升级提示"等噪音；
- `AppleMCEReporterDisabler` 关机器检查上报，避免部分机器上的随机重启。
