# 06 · 蓝牙

| 项 | 值 |
| --- | --- |
| 设备 | Intel 蓝牙，USB **`8087:0026`**，挂在 `HS10`（`locationID 0x14a00000`，internal 口） |
| 驱动 | **自编 `IntelBluetoothFirmware 2.5.4`** + `IntelBTPatcher 2.5.4` + `BlueToolFixup 2.7.3` |
| boot-args | `-ibtcompatbeta -btlfxboardid` |
| NVRAM | `bluetoothExternalDongleFailed=%00`、`bluetoothInternalControllerInfo=%00×14` |
| 状态 | ✅ 控制器正常实例化，`FirmwareLoaded=Yes`，A2DP 耳机 / BLE 键鼠可配对 |

## 卡点与解法（本机踩过的坑）

症状：`IntelBluetoothFirmware` 装上了、USB 设备也在，但 `BtIntel` / `IOBluetoothHostControllerUSBTransport` 零实例，`bluetoothd` 每秒刷 `[bm3_usb] Can't obtain vendorID and productID`。

1. **Tahoe 上第三方 kext 的 `IOLog` 不进统一日志**（`log show` 里一条 `IntelFirmware:` 都没有，`dmesg` 也读不到）。先把日志镜像成设备属性才能看到真实失败行：`Log.h` 里把每行日志累积进 8 KB 缓冲，`start()`/`probe()` 时 `setProperty("IBTLog")`。
2. 读出真实失败行：`Device revision is 2 / Secure boot enabled / OTP lock enabled / API lock enabled` → `Failed to load Intel firmware file ibt-0093-4150.sfi` → `Download firmware failed`。
3. `lshbluesky v2.5.4` 的 `fw/` 里只有 `ibt-0093-0041` 与 `ibt-1040-4150`，**缺 `ibt-0093-4150`**。从 `linux-firmware` 取 `.sfi` + `.ddc` 放进 `fw/`。
4. **Xcode 增量构建不会重跑生成 `FwBinary.cpp` 的 Run Script**，必须手动执行：

```bash
python3 -c 'import sys;sys.path.append("scripts");import zlib_compress_fw;zlib_compress_fw.process_files("IntelBluetoothFirmware/FwBinary.cpp","IntelBluetoothFirmware/fw/")'
```

条目 87 → 89，再 `xcodebuild -target IntelBluetoothFirmware`。

### 现场核查命令

```bash
ioreg -n "IOUSBHostDevice@14a00000" -l | grep -o '"IBTLog" = "[^"]*"'   # 驱动自己的日志
ioreg -n "IOUSBHostDevice@14a00000" -l | grep -E 'FirmwareLoaded|fw_name' # 固件是否落地
nvram -p | grep -i bluetooth
```

详见 [`docs/bluetooth-ibt-0093-4150.md`](../../docs/bluetooth-ibt-0093-4150.md)。

> 注：`system_profiler SPBluetoothDataType` 在本机 Tahoe 上始终空白，但蓝牙实际可用——那是报告接口问题，不是故障。
