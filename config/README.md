# 两份 OpenCore 配置：安装用 / 显卡装好后

OpenCore 只认 `EFI/OC/config.plist` 这一个文件名，所以两份模板以**改名切换**的方式使用：

```bash
cd ~/Desktop/黑苹果 && ./switch-config.sh status    # 看现在用的是哪份
./switch-config.sh install   # 切到安装用配置（改完重启生效）
./switch-config.sh gpu       # 切到显卡装好后的配置
```

脚本会把原来的 `config.plist` 备份成 `config.plist.bak-<时间戳>`，再拷贝模板过去；`ESP=` 环境变量可指向别的 ESP 路径。

## 两者的差异

| 项 | `config-install.plist`（装系统 / 进恢复模式） | `config-gpu.plist`（显卡栈装好后的日常） |
| --- | --- | --- |
| `UEFIGraphicsFB.kext` | **注入启用**（固件帧缓冲兜底：安装器 / 恢复模式没有 Metal，靠它点亮内屏） | 不注入（由 `XeGfxIntelFB` + AuxKC 里的 Metal 栈接管） |
| `xegfxaccelboot=1` | 去掉 | 保留 |
| `nmxintel` | 去掉 | 保留 |
| `-xedisp=1` | 去掉 | 保留 |
| `-xeintelfbhidpi` | 去掉 | 保留 |
| `gfxrst=4` | 去掉 | 保留 |
| 其余（`-v` `keepsyms=1` `debug=0x100` `-amfipassbeta` `ctra2=*` `dart=0` `itlwm_*` `voodoo-layout-id=97` 等） | 完全一致 | 完全一致 |
| 注入 kext 总数 | 34 | 33 |

理由：`XeGfx* / XeNative` 这一整套活在 `/Library/Extensions` + `AuxKC` 里，**安装环境和恢复模式没有 AuxKC**，这些 boot-arg 只会让探测阶段空转；安装/恢复阶段真正需要的是 `UEFIGraphicsFB` 提供的固件帧缓冲。

## 使用流程

1. **装系统**：目标盘 ESP 用 `config-install.plist`（改名为 `config.plist`），U 盘里的 EFI 直接拷这份；`-v` 已开，卡在哪一步能看到跑码。
2. 进系统后装显卡栈（`XeGfx*` → `/Library/Extensions`，重建 `AuxKC`）。
3. **切回日常**：`./switch-config.sh gpu`，重启。

## 注意

- 只改 `NVRAM` 与 `Kernel/Add` 两处，其余（`Booter` quirks、`DeviceProperties`、`ACPI`、`UEFI` 驱动）两份**一模一样**，避免"换配置就变砖"。
- `AppleVTD` 仍然不能开：两份都是 `DisableIoMapper=true` + `dart=0`。
- 这两份是**按本机实测驱动栈推导**的，安装版**尚未做一次真机全新安装验证**；真要装系统时建议先用 U 盘验证一遍再动目标盘。
