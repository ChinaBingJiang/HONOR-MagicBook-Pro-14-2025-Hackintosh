# FMBPManager · MagicBook Pro 14 硬件管家（本机专用版）

由 `change-48/HONOR-MagicBook-Art-14-2025-Hackintosh` 的 `apps/Art14Manager` 移植而来，适配本机：

- 机型：HONOR MagicBook Pro 14 2025（FMB-P）
- CPU：Intel Core Ultra 5 225H，14 核 = 4P + 8E + 2LPE（P 核 → a0/a8/a32/a40，E → a16…a30，LPE → a64/a66）
- GPU：Intel Arc 130T，`8086:7D51`
- 内屏：EDO14.55，3120×2080 @120Hz
- SMBIOS：MacBookPro16.2，macOS Tahoe 26.7.5

## 与原版差异
1. 全部机型文案、窗口/侧栏/报告标题改为 MagicBook Pro 14 2025；GPU 名 Arc 140T → Arc 130T。
2. 硬编码拓扑改为 14 核（4P+8E+2LPE），仅作为兜底；**优先解析 CpuTopologyRebuild 的 `A2HwpDump`**，本机实测与兜底一致。
3. Wi-Fi 状态字符串本地化：`spairport_status_disassociated` → 「已开启 · 未连接」，不再直接把系统原始键名显示在界面上。
4. `build.sh`：Xcode 路径改本机 `/Applications/Xcode.app`，产物 `FMBPManager.app`；图标改由 `assets/AppIcon-1024.png` 生成，原 `gen_icon.swift` 只做兜底（它在命令行下 exit 0 但不落盘）。
5. bundle id `com.arc130t.FMBPManager`，可执行名 `FMBPManager`。

## 构建
```bash
bash build.sh      # 编译 → 打包 → ad-hoc 签名 → 安装到 /Applications
```

## 只读说明
全部 SMC/IOKit 访问均为只读（`#KEY`、`TC0P/TC0D`、核温、`TG0P/TG0D`、`TB0T`、`PCPR/PCTR/PC0R`、`FNum/F0Ac`），不含任何写风扇/写 SMC 的代码。

## 命令行
```bash
/Applications/FMBPManager.app/Contents/MacOS/FMBPManager --dump         # 文本诊断报告
/Applications/FMBPManager.app/Contents/MacOS/FMBPManager --dump-bench   # 追加 1T/14T 测频
```
