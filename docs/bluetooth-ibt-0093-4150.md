# 蓝牙：`8087:0026` "驱动在、控制器不在"的完整解法

## 症状

- USB 侧正常：`HS10@14a00000 enumerated 0x8087/0026/0002`，两个 `IOUSBHostInterface` 都在；
- `IntelBluetoothFirmware selected configuration 1` 也打了；
- 但 `BtIntel` / `IntelBluetoothOpsGen1/2/3` 全部 0 实例，Apple 的 `IOBluetoothHostControllerUSBTransport` 也没有实例；
- `bluetoothd` 每秒刷：`[bm3_usb] Can't obtain vendorID and productID -- try again`。

## 关键方法：把 kext 日志镜像到 ioreg

Tahoe 上**第三方 kext 的 `IOLog` 不进统一日志**（`log show` 里一条都没有，`dmesg` 也读不到，而二进制确实 import 了 `_IOLog`）。所以按常规方式排查只会得到"没有错误日志"的假象。

做法：改 `IntelBluetoothFirmware/Log.h`，把每行日志用 `snprintf` 组好后 `IOLog` **并同时累积到 8 KB 缓冲**，`gIBTLogProvider` 在 `probe()` / `start()` 时置为 provider，`setProperty("IBTLog")` 写进设备属性：

```bash
ioreg -n "IOUSBHostDevice@14a00000" -l | grep -o '"IBTLog" = "[^"]*"'
```

## 读出的真实失败行

```
Device revision is 2
Secure boot enabled / OTP lock enabled / API lock enabled
Bootloader timestamp 2022.18 buildtype 1 build 16362
Failed to load Intel firmware file ibt-0093-4150.sfi
Download firmware failed
```

## 根因与修法

`lshbluesky v2.5.4` 的 `fw/` 里只有 `ibt-0093-0041` 与 `ibt-1040-4150`，**独独缺 `ibt-0093-4150`**。从 `linux-firmware` 取：

```
https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git/plain/intel/ibt-0093-4150.sfi   (878,992 B)
https://git.kernel.org/pub/scm/linux/kernel/git/firmware/linux-firmware.git/plain/intel/ibt-0093-4150.ddc   (4 B)
```

放进 `IntelBluetoothFirmware/fw/` 之后，**必须手动重生成 `FwBinary.cpp`**（Xcode 增量构建会跳过那个 Run Script，否则固件名永远不会进二进制）：

```bash
python3 -c 'import sys;sys.path.append("scripts");import zlib_compress_fw;zlib_compress_fw.process_files("IntelBluetoothFirmware/FwBinary.cpp","IntelBluetoothFirmware/fw/")'
# 条目 87 → 89
xcodebuild -target IntelBluetoothFirmware -configuration Release -arch x86_64 CODE_SIGNING_ALLOWED=NO
```

装机后重启。

## 验收证据

- 设备名变成 `Bluetooth USB Host Controller@14a00000`
- `FirmwareLoaded = Yes`，`fw_name = ibt-0093-4150.sfi`
- `IntelBluetoothFirmware` 实例数 = 1
- `bluetoothd` 在跑 `Server.LE.Scan ShouldScan=1`
- A2DP 耳机、BLE 键鼠可配对

## NVRAM 那两条键

`bluetoothExternalDongleFailed` 原本是 `%01`（只是**失败结果**的标记，不是原因）；改成 `%00` + `bluetoothInternalControllerInfo` 全零后重启仍回到 `%01` —— 说明它由驱动在失败时重写，不能当修复手段。

## 遗留

`BlueToolFixup 2.7.3` 与 `IntelBTPatcher 2.5.4` 目前并存且可用；若蓝牙再出问题，先怀疑两者叠加，可二选一验证。
