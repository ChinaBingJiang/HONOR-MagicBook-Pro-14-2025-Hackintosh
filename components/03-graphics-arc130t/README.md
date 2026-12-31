# 03 · 显卡与显示（Intel Arc 130T）

- **GPU**：`Intel Arc 130T`，PCI `8086:7D51` @ `0:2:0`（与 Art 14 的 Arc 140T 同 ID，不同 SKU）
- **驱动栈（WTL Intel Gfx）**：
  - `XeGfx 0.0.44`（`org.watchthelight.XeGfx`）—— 内核侧主体
  - `XeGfxAccel 0.1`、`XeGfxAGDC 0.1`、`XeGfxDisplay 0.5`、`XeGfxIntelFB 0.5`
  - `XeNative 0.17`（`org.xenative.XeNative`）+ `org.xenative.stride` LaunchDaemon
  - `WhateverGreen 1.7.2`（本机 `-wegoff` 关闭其显卡修补，仅保留其它功能）
  - `UEFIGraphicsFB`（安装器 / 非 Metal 阶段的固件帧缓冲）
- **boot-args 相关**：`xegfxaccelboot=1 nmxintel -xedisp=1 -xeintelfbhidpi gfxrst=4`
- **状态**：`XeGfx Stage=7`，Metal 可用，实际统一显存约 `9.5–9.7 GB`；`DeviceProperties` 只注入 `model` + `VRAM,totalMB=16384`（纯外观）

## 显示

| 项 | 值 |
| --- | --- |
| 面板 | `EDO14.55`（`0x148F:0x4179`），eDP OLED |
| 物理分辨率 | `3120 × 2080`，`rowBytes = 12544`（`Pitch=12544`） |
| 当前模式 | **仅 1 个**：`1560 × 1040` point `@120.00 Hz` |
| HiDPI | 2×（`1560×1040` 桌面） |

## ESP 里的位置

`XeGfx*` 与 `XeNative` **只放在 `/Library/Extensions`**（由 `AuxKC` 加载），ESP 不保留副本；ESP 只留 `UEFIGraphicsFB`（安装/恢复阶段兜底，配合 `config-install.plist` 注入）。

## 排查要点

- **不要升级到 labs 上更新的显卡包**：本机换新后卡开机循环，已回滚。当前这组版本是唯一实测能进系统且 Metal 正常的组合。
- 回滚必须整份替换 `AuxiliaryKernelExtensions.kc` + `/Library/Extensions` 下的 kext 集合，只换单个文件会 boot 失败。
- 内屏多档分辨率**未实现**，三条路线全部排除，见 [`docs/display-scaled-desktop-attempts.md`](../../docs/display-scaled-desktop-attempts.md)。
