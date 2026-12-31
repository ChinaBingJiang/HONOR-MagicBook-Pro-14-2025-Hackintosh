# 10 · 内屏、亮度与环境光

| 项 | 值 |
| --- | --- |
| 面板 | `EDO14.55`，VendorID `0x148F` / ProductID `0x4179` |
| 分辨率 | `3120×2080` @120 Hz，14.6"，3:2，OLED |
| 当前桌面 | `1560×1040`（2× HiDPI），**只有这一个模式** |
| 亮度 | `SSDT-PNLF` + `BrightnessKeys 1.0.4`，亮度键可用 |
| 环境光 | `SSDT-ALS0` + `SMCLightSensor`，`chan0` 有读数（约 300） |

## 显示器 override 现状

`/Library/Displays/Contents/Resources/Overrides/DisplayVendorID-148f/DisplayProductID-4179` 已放置（含 6 档 scaled 分辨率），效果是**显示器名字变成 `EDO14.55 (scaled test)`**，但系统仍只有 1 个模式可切 —— 说明模式表由显卡驱动提供，override 只能改名字，不能凭空造模式。

因此：**要更多分辨率必须改 `XeGfxDisplay` 的模式表**，见 [`docs/display-scaled-desktop-attempts.md`](../../docs/display-scaled-desktop-attempts.md)。
