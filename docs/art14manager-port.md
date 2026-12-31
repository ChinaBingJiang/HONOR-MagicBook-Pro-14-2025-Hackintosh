# FMBPManager：把 `Art14Manager` 移植成本机专用

## 可行性判断（读源码，不靠感觉）

- `grep -E "SMCWriteKey|kSMCWriteKey|setFan|smc_write"` → **0 命中**：纯只读监控壳子；
- 机型耦合点只有：窗口/侧栏/报告标题字符串、GPU 名称与 PCI ID、硬编码 CPU 拓扑、`build.sh` 里的 Xcode 路径与产物名、`Info.plist` 的 bundle id / 可执行名。

## 实际改动

| 项 | 原值 | 现值 |
| --- | --- | --- |
| 机型文案 | HONOR MagicBook Art 14 2025 | HONOR MagicBook Pro 14 2025 |
| GPU | `Arc 140T` | `Arc 130T` |
| 拓扑兜底 | 6P + 8E + 2LPE（16 项） | 4P + 8E + 2LPE（14 项） |
| APIC 排布 | P0/P1@a0/a8、E0–E7@a16…a30、P2–P5@a32… | P0/P1@a0/a8、E0–E7@a16…a30、P2/P3@a32/a40、LPE0/1@a64/a66 |
| 测频文案 | 1T / 16T | 1T / 14T |
| bundle id | `com.arc140t.Art14Manager` | `com.arc130t.FMBPManager` |
| 构建 | `/Users/change48/Downloads/Xcode.app` | `/Applications/Xcode.app` |

## 拓扑不要硬编码

程序本身支持解析 `CpuTopologyRebuild` 的 `A2HwpDump`，**优先用真实 dump**，硬编码只在解析失败时兜底。本机实测 dump 与兜底完全一致：

```
P: a0 a8 a32 a40
E: a16 a18 a20 a22 a24 a26 a28 a30
LPE: a64 a66
# A2Status: d1=4P+0H+8E+0X unify_lpe=2
```

## `build.sh` 的两个坑

1. `gen_icon.swift`（AppKit `NSBitmapImageRep` 画图）从命令行 `swift` 跑会 **exit 0 但一个字节都不写**，在 `set -e` 下导致后面 `sips` / `cp` 全部 skip 并中止构建。→ 图标改成外部图片 `assets/AppIcon-1024.png` 生成 iconset，原脚本只做兜底。
2. 安装目标写死 `/Applications/xxx.app`，Xcode 路径写死作者本机路径，必须一起改。

## 顺带修的原版问题

Wi-Fi 状态直接显示系统原始键名（`spairport_status_disassociated`），现在映射成中文「已开启 · 未连接」。

## 验收

```bash
/Applications/FMBPManager.app/Contents/MacOS/FMBPManager --dump        # 10 个模块的诊断报告
/Applications/FMBPManager.app/Contents/MacOS/FMBPManager --dump-bench  # 追加 1T/14T 测频
```

> **如实说明**：内置测频法给出的绝对频率偏低（本机 1T 实测 2.28 GHz、14T 2.45–2.74 GHz，而 225H 单核标称约 4.8 GHz），只适合看相对关系与"P 核命中比例"，不要当实际频率读。
