# 04 · 音频

- **方案**：`VoodooHDA_BL 3.7.0`（`org.voodoo.driver.VoodooHDA`）为当前实际出声的驱动，`boot-args` 里 `voodoo-layout-id=97`
- **同时注入**：`AppleALC 1.9.9`、`SimpleHDA 1.0.3`（`cn.laobamac.SimpleHDA`）
- **状态**：默认输出 `Internal Speakers`，默认输入 `Line In`，音量/静音键正常
- **System Information 显示**：`VoodooHDA (layout-id=97)`

## 排查要点

- 三套音频驱动并存是"能用但容易互相干扰"的组合：先确认到底是哪一套在出设备节点（`ioreg -l | grep -i audio` + `system_profiler SPAudioDataType`），再决定二选一。
- 改 layout-id 会同时影响 `AppleALC` 与 `VoodooHDA`，一次只动一处并留回滚。
