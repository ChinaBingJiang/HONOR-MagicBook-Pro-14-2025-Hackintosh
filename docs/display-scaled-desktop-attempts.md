# 内屏多档分辨率：三条路线与结论

**目标**：3120×2080@120 的内屏，除现有 `1560×1040@2x` 外，再可选 `1872×1248` 这类 scaled 桌面（想要更大的可用空间，而不是降低清晰度）。

**结论**：三条路线全部走死，根因是 **模式表由 `XeGfxDisplay` 提供，系统只认驱动报上来的 1 个模式**。

## 路线 1：显示器 override（无效但对名字有效）

放置 `/Library/Displays/Contents/Resources/Overrides/DisplayVendorID-148f/DisplayProductID-4179`，内含 6 档 scaled 分辨率。

- 系统接受了 override：显示器名变成 `EDO14.55 (scaled test)`
- 但 `tools/modes` 显示仍只有 **1 个模式**：`3120x2080 → point 3120x2080 @120.00 Hz 1x`
- 结论：override 只能影响名字/外观，不能给驱动侧增加模式

## 路线 2：给上游提 issue（无回应）

<https://github.com/watchthelight-labs/WTLIntelGfx/issues/64> —— 请求"把核心的模式表暴露出来，让 `XeGfxDisplay` 能提供 scaled 桌面"。issue 由本机作者提交，未获回复。

## 路线 3：给 `XeGfxDisplay 0.5` 打二进制补丁（被 NVRAM 门禁挡住）

思路：在 kext 里挂一个布尔开关，把额外模式塞进模式表。

- 补丁代码在这台机器上**一次都没有执行**：驱动里带 NVRAM 门禁，日志为
  `claim probe: no xegfx-disp-phase/trial in NVRAM; declining, IntelFB keeps the panel`
- 为此走过两次装机 + AuxKC 重建，两次都卡在同一门禁，只能进恢复模式回滚
- 结论：这个补丁路径设计上就不适合本机，别再试

## 现在可行的方向（未实施）

1. 跟上游确认模式表是否可通过 `DeviceProperties` 注入（比改二进制干净）；
2. 使用第三方 HiDPI 分辨率工具（如作者的 `universal-macos-hidpi`）—— 但**本机实测 BetterDisplay 需要激活，已卸载**，用户不接受需激活的闭源工具；
3. 等 `XeGfxDisplay` 后续版本自己把模式表暴露出来。

## 回滚纪律（血泪）

- 改 `/Library/Extensions` 下的显卡 kext 前，**整份备份** `AuxiliaryKernelExtensions.kc` 与 `L/E` 目录；
- 回滚要**整集合替换**，只换单个文件会 boot 失败；
- 显卡栈升级到上游新版本会导致**开机循环**（`XeGfx` 加载后不返回），本机已回滚，当前版本组合是唯一实测可用的。
