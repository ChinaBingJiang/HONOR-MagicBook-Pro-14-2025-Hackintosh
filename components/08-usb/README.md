# 08 · USB

- **方案**：`USBToolBox 1.2.0` + `UTBMap 1.0`（注入型 map）+ `UTBDefault` + `XHCI-unsupported 0.9.2`
- **端口**：`HS01–HS12` + `SS01/SS02`，其中 **`HS03`、`HS10` 为 internal(255)**（`HS10` = 蓝牙 `8087:0026`）
- **实测设备**：FHD Camera、USB2.0 Hub、USB3.0 Card Reader、AX88179A（USB 网卡）、USB Billboard Device、USB4 硬盘盒等
- **状态**：✅ 各口插拔正常

## 排查要点

- 某口插盘没反应时，先分清是固件层看不到（BIOS/EC 关了口）还是 macOS 侧映射没配对：`ioreg -p IOUSB -l -w0` 看端口枚举，再看 `UTBMap` 里有没有该 `port`。
- `HS03` 是内屏触控相关的 internal 口，改 map 时不要删。
