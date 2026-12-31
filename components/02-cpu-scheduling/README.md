# 02 · CPU 与调度（Arrow Lake-H）

- **CPU**：Intel Core Ultra 5 225H · **14 核 = 4P + 8E + 2LPE** · 无超线程 · `hw.ncpu=14`、`hw.logicalcpu=14`
- **驱动**：`CpuTopologyRebuild 2.1.0`（`A2-2.2.0-hwp-2026-12-08`）+ `CpuTscSync 1.1.2` + `CPUFriend 1.3.0` + `CPUFriendDataProvider 1.0.1`
- **boot-args**：`ctra2=unifypset ctra2_hwp=auto -cpufbeta -cputsbeta`
- **状态**：`A2HwpPatched=true`、`A2InvariantsOK=true`，14 核全部在线，P/E/LPE 归位

## 真实拓扑（来自 `CpuTopologyRebuild` 的 `A2HwpDump`，不是猜的）

| 类别 | APIC ID | 数量 |
| --- | --- | --- |
| P 核 | `a0` `a8` `a32` `a40` | 4 |
| E 核 | `a16` `a18` `a20` `a22` `a24` `a26` `a28` `a30` | 8 |
| LPE | `a64` `a66` | 2 |

读取方式：

```bash
ioreg -r -l -n CpuTopologyRebuild | grep -o '"A2HwpDump" = "[^"]*"'
# A2Status 里另有 d1=4P+0H+8E+0X unify_lpe=2
```

## 排查要点

- 兄弟机型（如 Art 14 的 255H/258V，6P+8E+2LPE）拓扑**不能照抄**，核数不同，照抄会把 P 核算错。
- 只在 `ctra2=unifypset` 下才能让 XNU 看到统一的 perflevel；去掉后 E 核调度的表现会明显变差。
