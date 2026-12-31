import Foundation
import SwiftUI

enum HealthLevel: String, Codable {
    case ok = "正常"
    case warn = "注意"
    case error = "异常"
    case info = "提示"
    case unsupported = "未支持"

    var color: Color {
        switch self {
        case .ok: return .green
        case .warn: return .orange
        case .error: return .red
        case .info: return .blue
        case .unsupported: return .secondary
        }
    }
}

enum SidebarSection: String, CaseIterable, Identifiable {
    case overview = "系统概览"
    case core = "核心硬件"
    case peripherals = "连接与外设"
    case system = "系统与驱动"

    var id: String { rawValue }
}

enum ComponentTab: String, CaseIterable, Identifiable {
    case overview
    case cpu
    case gpu
    case memoryStorage
    case battery
    case network
    case bluetooth
    case input
    case audio
    case usbSensors
    case system

    var id: String { rawValue }

    var section: SidebarSection {
        switch self {
        case .overview: return .overview
        case .cpu, .gpu, .memoryStorage, .battery: return .core
        case .network, .bluetooth, .input, .audio, .usbSensors: return .peripherals
        case .system: return .system
        }
    }

    var title: String {
        switch self {
        case .overview: return "总览"
        case .cpu: return "处理器与调度"
        case .gpu: return "显卡与显示"
        case .memoryStorage: return "内存与存储"
        case .battery: return "电池与电源"
        case .network: return "网络与无线"
        case .bluetooth: return "蓝牙"
        case .input: return "触控板与输入"
        case .audio: return "音频"
        case .usbSensors: return "USB 与传感器"
        case .system: return "引导、驱动与服务"
        }
    }

    var sfSymbol: String {
        switch self {
        case .overview: return "macbook"
        case .cpu: return "cpu"
        case .gpu: return "display"
        case .memoryStorage: return "memorychip"
        case .battery: return "battery.100percent"
        case .network: return "wifi"
        case .bluetooth: return "wave.3.right"
        case .input: return "hand.draw"
        case .audio: return "speaker.wave.3.fill"
        case .usbSensors: return "sensor.tag.radiowaves.forward"
        case .system: return "gearshape.2.fill"
        }
    }

    var iconColor: Color {
        switch self {
        case .overview: return .blue
        case .cpu: return .indigo
        case .gpu: return .purple
        case .memoryStorage: return .teal
        case .battery: return .green
        case .network: return .blue
        case .bluetooth: return .cyan
        case .input: return .orange
        case .audio: return .pink
        case .usbSensors: return .mint
        case .system: return .gray
        }
    }

    static func tabs(in section: SidebarSection) -> [ComponentTab] {
        allCases.filter { $0.section == section }
    }
}

// MARK: - CPU & HWP Models

enum CoreTopologyKind: String {
    case pCore = "P 核"
    case eCore = "E 核"
    case lpeCore = "LPE 核"
    case unknown = "未知"

    var color: Color {
        switch self {
        case .pCore: return .indigo
        case .eCore: return .teal
        case .lpeCore: return .mint
        case .unknown: return .gray
        }
    }
}

struct CoreUsageItem: Identifiable {
    let id: Int // logical cpu index 0..15
    let label: String // P0..P5, E0..E7, LPE0..LPE1
    let kind: CoreTopologyKind
    let apicId: Int
    let usagePercent: Double
}

struct HwpCoreRow: Identifiable {
    let id: Int // c0..c15
    let label: String
    let kind: CoreTopologyKind
    let apicId: Int
    let capHi: Int
    let capGuar: Int
    let capEff: Int
    let capLow: Int
    let reqMin: Int
    let reqMax: Int
    let reqDes: Int
    let reqEpp: Int
    let reqPkg: Int
}

struct CpuBenchResult {
    let timestamp: Date
    let singleBestGhz: Double
    let singleAvgGhz: Double
    let singleBestMs: Double
    let singlePHits: Int
    let singleTrialsCount: Int
    let multiWallMs: Double
    let multiMinGhz: Double
    let multiAvgGhz: Double
    let multiMaxGhz: Double
    let multiThreadCount: Int
    let singleTrialsSummary: [String]
}

struct CpuSnapshot {
    var brandString: String = "Intel Core Ultra 7 255H"
    var logicalCount: Int = 16
    var physicalCount: Int = 16
    var totalUsagePercent: Double = 0
    var loadAvg1: Double = 0
    var loadAvg5: Double = 0
    var loadAvg15: Double = 0
    var cores: [CoreUsageItem] = []

    // CpuTopologyRebuild A2
    var ctrPresent: Bool = false
    var ctrVersionInfo: String = "未检测到"
    var ctrStatusRaw: String = ""
    var a2HwpPatched: Bool = false
    var a2HwpRefreshed: Int = -1
    var a2ValidateRan: Bool = false
    var a2PostRan: Bool = false
    var a2InvariantsOK: Bool = false
    var pl1Watts: Double? = nil
    var pl2Watts: Double? = nil
    var plLocked: Bool? = nil
    var turboRatios: [Int] = []
    var epbValue: Int? = nil
    var hwpEnabled: Bool = false
    var hwpRows: [HwpCoreRow] = []

    // SMC
    var pkgTempC: Double? = nil
    var pkgPowerW: Double? = nil
    var iaPowerW: Double? = nil
    var gtPowerW: Double? = nil

    var health: HealthLevel {
        if !ctrPresent { return .error }
        if a2HwpPatched && a2InvariantsOK { return .ok }
        return .warn
    }
}

// MARK: - GPU & Display Models

struct GpuSnapshot {
    var pciDeviceId: String = "0x7d51"
    var pciVendorId: String = "0x8086"
    var pciLocation: String = "0:2:0"
    var spModelName: String = "Display"
    var spVramDisplay: String = "24 MB"
    var devicePropModel: String? = nil
    var devicePropVramMB: Int? = nil
    var iofbMemoryBytes: UInt64 = 0

    // Display panel
    var displayName: String = "EDO14.55"
    var resolution: String = "3120 x 2080"
    var uiLooksLike: String = "1560 x 1040 @ 120.00Hz"
    var scanoutPitch: Int = 0
    var fbVersion: String = ""
    var fbReady: Bool = false
    var vblankCount: Int64 = 0

    // Metal & NMXAccel
    var metalName: String = "未检测到"
    var metalUnified: Bool = false
    var metalRecommendedBytes: UInt64 = 0
    var metalCurrentAllocBytes: UInt64 = 0
    var gartSizeBytes: UInt64 = 0
    var inUseVidBytes: UInt64 = 0
    var surfaceCount: Int64 = 0
    var textureCount: Int64 = 0
    var recoveryCount: Int64 = 0

    // XeGfx sysctl
    var stage: Int = -1
    var gtActMhz: Int = 0
    var gtReqMhz: Int = 0
    var gtMinMhz: Int = 0
    var gtMaxMhz: Int = 0
    var gtBoostMhz: Int = 0
    var dynBoostMhz: Int = 0
    var flipsCount: Int64 = 0
    var agdcActive: Bool = false
    var agdcK5: Bool = false
    var bootSummary: String = ""
    var timingSummary: String = ""
    var rqSummary: String = ""
    var ebSummary: String = ""
    var pageOffSummary: String = ""

    // Shader cache
    var spvFileCount: Int = 0
    var spvTotalBytes: UInt64 = 0
    var spvPermOctal: String = ""
    var xemtlMissCount: Int? = nil

    var health: HealthLevel {
        if stage != 7 || !fbReady { return .error }
        if spvPermOctal != "1777" || dynBoostMhz < 1500 { return .warn }
        return .ok
    }
}

// MARK: - Memory & Storage Models

struct MemoryStorageSnapshot {
    var totalBytes: UInt64 = 0
    var activeBytes: UInt64 = 0
    var wiredBytes: UInt64 = 0
    var compressedBytes: UInt64 = 0
    var cachedBytes: UInt64 = 0
    var freeBytes: UInt64 = 0
    var swapTotalBytes: UInt64 = 0
    var swapUsedBytes: UInt64 = 0

    // NVMe & Volume
    var nvmeModel: String = "未检测到"
    var nvmeSize: String = ""
    var nvmeLinkSpeed: String = ""
    var nvmeLinkWidth: String = ""
    var nvmeSmartStatus: String = ""
    var nvmeTrimSupport: String = ""
    var nvmeRevision: String = ""

    var rootTotalBytes: UInt64 = 0
    var rootAvailableBytes: UInt64 = 0
    var sleepImageExists: Bool = false
    var sleepImageBytes: UInt64 = 0
    var fileVaultStatus: String = "未知"

    var usedBytes: UInt64 {
        activeBytes + wiredBytes + compressedBytes
    }

    var usedRatio: Double {
        totalBytes > 0 ? min(1.0, Double(usedBytes) / Double(totalBytes)) : 0
    }

    var health: HealthLevel {
        if nvmeSmartStatus.lowercased() == "failing" { return .error }
        if usedRatio > 0.90 { return .warn }
        return .ok
    }
}

// MARK: - Battery & Power Models

struct BatterySnapshot {
    var installed: Bool = false
    var percent: Int = 0
    var isCharging: Bool = false
    var externalConnected: Bool = false
    var fullyCharged: Bool = false
    var currentCapacityMah: Int = 0
    var maxCapacityMah: Int = 0
    var designCapacityMah: Int = 0
    var cycleCount: Int = 0
    var voltageMv: Int = 0
    var instantAmperageMa: Int64 = 0
    var adapterWatts: Int = 0
    var tempC: Double = 0
    var tempIsFallbackEstimate: Bool = false
    var avgTimeToEmptyMin: Int = 0

    // pmset
    var batteryLowPowerMode: String = "-"
    var batteryHibernateMode: String = "-"
    var batteryDisplaySleep: String = "-"
    var batterySleep: String = "-"
    var acLowPowerMode: String = "-"
    var acHibernateMode: String = "-"
    var acDisplaySleep: String = "-"
    var acSleep: String = "-"
    var thermSummary: String = ""

    var healthPercent: Double {
        designCapacityMah > 0 ? (Double(maxCapacityMah) / Double(designCapacityMah)) * 100.0 : 0
    }

    var liveWatts: Double {
        (Double(voltageMv) * Double(instantAmperageMa)) / 1_000_000.0
    }

    var stateLabel: String {
        if !installed { return "未检测到电池" }
        if fullyCharged { return "已充满" }
        if isCharging { return "正在充电" }
        if externalConnected { return "已接电源（未充电）" }
        return "电池供电中"
    }

    var health: HealthLevel {
        if !installed { return .warn }
        if healthPercent > 0 && healthPercent < 75 { return .warn }
        if batteryLowPowerMode == "1" { return .warn }
        return .ok
    }
}

// MARK: - Network, Bluetooth, Input, Audio, USB/Sensors, System Models

struct NetworkSnapshot {
    var wifiCardType: String = "Intel Wi-Fi 6E AX211"
    var wifiDriver: String = "AirportItlwm"
    var wifiStatus: String = "未知"
    var wifiRawStatus: String = "-"
    var wifiConnected: Bool = false
    var wifiPhyMode: String = "-"
    var wifiChannel: String = "-"
    var wifiTxRate: String = "-"
    var wifiCountryCode: String = "-"
    var wifiInterface: String = "en1"
    var wifiIpv4: String = "无"
    var isOn2Ghz: Bool = false

    var ethInterface: String = "en0"
    var ethDriver: String = "NullEthernet"
    var ethPresent: Bool = false
    var ethUp: Bool = false

    var health: HealthLevel {
        if wifiConnected || wifiStatus.lowercased().contains("connected") {
            return isOn2Ghz ? .warn : .ok
        }
        return .warn
    }
}

struct BluetoothDeviceItem: Identifiable {
    let id = UUID()
    let name: String
    let minorType: String
    let vendorId: String
    let productId: String
    let connected: Bool
}

struct BluetoothSnapshot {
    var powerOn: Bool = false
    var transport: String = "USB"
    var firmwareVersion: String = "-"
    var chipset: String = "-"
    var supportedServices: String = "-"
    var devices: [BluetoothDeviceItem] = []

    var health: HealthLevel {
        powerOn ? .ok : .warn
    }
}

struct InputSnapshot {
    var trackpadPresent: Bool = false
    var vendorIdHex: String = "-"
    var productIdHex: String = "-"
    var openedByEventSystem: Bool = false
    var gpioClass: String = "-"
    var gpioMatched: String = "-"
    var gpioPinDiag: String = "-"
    var gpioBootPreInit: String = "-"
    var ps2KeyboardLoaded: Bool = false

    var health: HealthLevel {
        if trackpadPresent && openedByEventSystem && !gpioMatched.isEmpty && gpioMatched != "-" {
            return .ok
        }
        return trackpadPresent ? .warn : .error
    }
}

struct AudioDeviceItem: Identifiable {
    let id = UUID()
    let name: String
    let manufacturer: String
    let transport: String
    let outputChannels: Int
    let inputChannels: Int
    let isDefaultOutput: Bool
    let isDefaultInput: Bool
}

struct AudioSnapshot {
    var driverName: String = "VoodooHDA"
    var layoutId: Int = 97
    var devices: [AudioDeviceItem] = []

    var defaultOutputName: String {
        devices.first(where: { $0.isDefaultOutput })?.name ?? "无"
    }

    var defaultInputName: String {
        devices.first(where: { $0.isDefaultInput })?.name ?? "无"
    }

    var health: HealthLevel {
        devices.contains(where: { $0.isDefaultOutput }) ? .ok : .warn
    }
}

struct UsbDeviceItem: Identifiable {
    let id = UUID()
    let name: String
    let vendorName: String
    let vendorId: String
    let productId: String
    let speed: String
    let busName: String
}

struct CoreTempItem: Identifiable {
    let id: String
    let celsius: Double
}

struct UsbSensorsSnapshot {
    var smcAvailable: Bool = false
    var smcTotalKeys: Int = 0
    var cpuPkgTempC: Double? = nil
    var gpuTempC: Double? = nil
    var coreTemps: [CoreTempItem] = []
    var pkgPowerW: Double? = nil
    var iaPowerW: Double? = nil
    var gtPowerW: Double? = nil
    var railPowerW: Double? = nil
    var fanCount: Int = 0
    var fan0Rpm: Double? = nil
    var fan1Rpm: Double? = nil
    var ambientLightAvailable: Bool = false
    var ambientValid: Bool = false
    var ambientChan0: Int = 0
    var lmuControllerActive: Bool = false
    var lidAvailable: Bool = false
    var lidClosed: Bool = false

    var usbControllers: [String] = []
    var usbDevices: [UsbDeviceItem] = []
    var cameraNames: [String] = []

    var health: HealthLevel {
        if !smcAvailable { return .warn }
        if let t = cpuPkgTempC, t >= 92.0 { return .warn }
        return .ok
    }
}

struct KextItem: Identifiable {
    let id: String
    let index: Int
    let bundleId: String
    let version: String
    let note: String
}

struct DaemonItem: Identifiable {
    let id: String
    let label: String
    let fileName: String
    let state: String
    let health: HealthLevel
    let detail: String
}

struct CrashReportItem: Identifiable {
    let id: String
    let fileName: String
    let modifiedDate: String
    let isKnownEarlyWindowServer: Bool
}

struct SystemInfoSnapshot {
    var macOSVersion: String = ""
    var macOSBuild: String = ""
    var darwinRelease: String = ""
    var smbiosModel: String = ""
    var uptimeSeconds: TimeInterval = 0
    var bootArgsRedacted: String = ""
    var kexts: [KextItem] = []
    var daemons: [DaemonItem] = []
    var spotlightRootStatus: String = ""
    var spotlightTestVolStatus: String = ""
    var recentDiagnostics: [CrashReportItem] = []

    var health: HealthLevel {
        if kexts.isEmpty { return .warn }
        if daemons.contains(where: { $0.health == .error }) { return .warn }
        return .ok
    }
}

// MARK: - Root Snapshot

struct SystemSnapshot {
    var updatedAt: Date = Date()
    var cpu = CpuSnapshot()
    var gpu = GpuSnapshot()
    var memoryStorage = MemoryStorageSnapshot()
    var battery = BatterySnapshot()
    var network = NetworkSnapshot()
    var bluetooth = BluetoothSnapshot()
    var input = InputSnapshot()
    var audio = AudioSnapshot()
    var usbSensors = UsbSensorsSnapshot()
    var system = SystemInfoSnapshot()

    func health(for tab: ComponentTab) -> HealthLevel {
        switch tab {
        case .overview: return overallHealth
        case .cpu: return cpu.health
        case .gpu: return gpu.health
        case .memoryStorage: return memoryStorage.health
        case .battery: return battery.health
        case .network: return network.health
        case .bluetooth: return bluetooth.health
        case .input: return input.health
        case .audio: return audio.health
        case .usbSensors: return usbSensors.health
        case .system: return system.health
        }
    }

    var overallHealth: HealthLevel {
        let levels = [
            cpu.health, gpu.health, memoryStorage.health, battery.health,
            network.health, bluetooth.health, input.health, audio.health,
            usbSensors.health, system.health
        ]
        if levels.contains(.error) { return .error }
        if levels.contains(.warn) { return .warn }
        return .ok
    }

    var healthScore: Int {
        let levels = [
            cpu.health, gpu.health, memoryStorage.health, battery.health,
            network.health, bluetooth.health, input.health, audio.health,
            usbSensors.health, system.health
        ]
        var score = 100
        for l in levels {
            switch l {
            case .error: score -= 18
            case .warn: score -= 5
            default: break
            }
        }
        return max(0, score)
    }
}

// MARK: - Formatting & Sanitized Diagnostic Report

enum Formatters {
    static func bytes(_ b: UInt64) -> String {
        let gb = Double(b) / 1_073_741_824.0
        if gb >= 1.0 {
            return String(format: "%.2f GB", gb)
        }
        let mb = Double(b) / 1_048_576.0
        return String(format: "%.1f MB", mb)
    }

    static func uptime(_ sec: TimeInterval) -> String {
        let total = Int(max(0, sec))
        let d = total / 86400
        let h = (total % 86400) / 3600
        let m = (total % 3600) / 60
        if d > 0 { return "\(d) 天 \(h) 小时 \(m) 分钟" }
        if h > 0 { return "\(h) 小时 \(m) 分钟" }
        return "\(m) 分钟"
    }
}

enum DiagnosticReportFormatter {
    static func format(_ s: SystemSnapshot, bench: CpuBenchResult? = nil) -> String {
        let df = DateFormatter()
        df.dateFormat = "yyyy-MM-dd HH:mm:ss"
        var lines: [String] = []

        lines.append("# HONOR MagicBook Pro 14 2025 硬件诊断报告（已脱敏）")
        lines.append("生成时间: \(df.string(from: s.updatedAt))")
        lines.append("综合评分: \(s.healthScore)/100 (\(s.overallHealth.rawValue))")
        lines.append("系统: macOS \(s.system.macOSVersion) (\(s.system.macOSBuild)) / Darwin \(s.system.darwinRelease) / SMBIOS \(s.system.smbiosModel)")
        lines.append("运行时长: \(Formatters.uptime(s.system.uptimeSeconds))")
        lines.append("")

        lines.append("## 1. 处理器与调度 [\(s.cpu.health.rawValue)]")
        lines.append("- 型号: \(s.cpu.brandString) (\(s.cpu.logicalCount) 核)")
        lines.append(String(format: "- 实时占用: %.1f%% | Load Avg: %.2f, %.2f, %.2f", s.cpu.totalUsagePercent, s.cpu.loadAvg1, s.cpu.loadAvg5, s.cpu.loadAvg15))
        lines.append("- CpuTopologyRebuild: \(s.cpu.ctrVersionInfo) | A2HwpPatched=\(s.cpu.a2HwpPatched) | A2InvariantsOK=\(s.cpu.a2InvariantsOK)")
        if let pl1 = s.cpu.pl1Watts, let pl2 = s.cpu.pl2Watts {
            lines.append(String(format: "- 功耗墙: PL1=%.1f W, PL2=%.1f W, Lock=%@", pl1, pl2, (s.cpu.plLocked ?? false) ? "1" : "0"))
        }
        if !s.cpu.turboRatios.isEmpty {
            lines.append("- Turbo Ratio Limit (0x1AD): \(s.cpu.turboRatios.map(String.init).joined(separator: ","))")
        }
        if let t = s.cpu.pkgTempC {
            lines.append(String(format: "- 封装温度: %.1f °C", t))
        }
        if let w = s.cpu.pkgPowerW {
            lines.append(String(format: "- 封装功耗: %.2f W (IA: %.2f W, GT: %.2f W)", w, s.cpu.iaPowerW ?? 0, s.cpu.gtPowerW ?? 0))
        }
        if let b = bench {
            lines.append(String(format: "- 1T 实测: 最佳 %.2f GHz (%.1f ms), 均值 %.2f GHz, P核命中 %d/%d", b.singleBestGhz, b.singleBestMs, b.singleAvgGhz, b.singlePHits, b.singleTrialsCount))
            lines.append(String(format: "- %dT 并发: 墙钟 %.1f ms, 最低 %.2f / 均值 %.2f / 最高 %.2f GHz", b.multiThreadCount, b.multiWallMs, b.multiMinGhz, b.multiAvgGhz, b.multiMaxGhz))
        }
        lines.append("")

        lines.append("## 2. 显卡与显示 [\(s.gpu.health.rawValue)]")
        lines.append("- PCI: \(s.gpu.pciVendorId):\(s.gpu.pciDeviceId) @ \(s.gpu.pciLocation) | SP显示名: \(s.gpu.spModelName)")
        lines.append("- 面板: \(s.gpu.displayName) | \(s.gpu.resolution) | \(s.gpu.uiLooksLike) | Pitch=\(s.gpu.scanoutPitch)")
        lines.append("- Metal 实际统一显存: \(Formatters.bytes(s.gpu.metalRecommendedBytes)) (\(s.gpu.metalName))")
        lines.append("- 外观显存 (DeviceProperties VRAM,totalMB): \(s.gpu.devicePropVramMB.map { "\($0) MB" } ?? "未注入或待重启生效") | 系统信息显示: \(s.gpu.spVramDisplay)")
        lines.append("- IOFBMemorySize: \(Formatters.bytes(s.gpu.iofbMemoryBytes)) | GART: \(Formatters.bytes(s.gpu.gartSizeBytes))")
        lines.append("- XeGfx Stage=\(s.gpu.stage) | GT=\(s.gpu.gtActMhz) MHz (req \(s.gpu.gtReqMhz), min \(s.gpu.gtMinMhz), max \(s.gpu.gtMaxMhz), dynBoost \(s.gpu.dynBoostMhz) MHz)")
        lines.append("- spvcache: \(s.gpu.spvFileCount) 个文件, \(Formatters.bytes(s.gpu.spvTotalBytes)), 权限 \(s.gpu.spvPermOctal) | xemtl misses: \(s.gpu.xemtlMissCount.map(String.init) ?? "0")")
        lines.append("")

        lines.append("## 3. 内存与存储 [\(s.memoryStorage.health.rawValue)]")
        lines.append("- 内存: 总计 \(Formatters.bytes(s.memoryStorage.totalBytes)) | 已用 \(Formatters.bytes(s.memoryStorage.usedBytes)) (活跃 \(Formatters.bytes(s.memoryStorage.activeBytes)), 联动 \(Formatters.bytes(s.memoryStorage.wiredBytes)), 压缩 \(Formatters.bytes(s.memoryStorage.compressedBytes))) | Swap \(Formatters.bytes(s.memoryStorage.swapUsedBytes))/\(Formatters.bytes(s.memoryStorage.swapTotalBytes))")
        lines.append("- NVMe: \(s.memoryStorage.nvmeModel) (\(s.memoryStorage.nvmeSize)) | PCIe \(s.memoryStorage.nvmeLinkSpeed) \(s.memoryStorage.nvmeLinkWidth) | SMART \(s.memoryStorage.nvmeSmartStatus) | TRIM \(s.memoryStorage.nvmeTrimSupport)")
        lines.append("- 系统卷可用: \(Formatters.bytes(s.memoryStorage.rootAvailableBytes)) / \(Formatters.bytes(s.memoryStorage.rootTotalBytes)) | sleepimage: \(s.memoryStorage.sleepImageExists ? Formatters.bytes(s.memoryStorage.sleepImageBytes) : "已清理") | FileVault: \(s.memoryStorage.fileVaultStatus)")
        lines.append("")

        lines.append("## 4. 电池与电源 [\(s.battery.health.rawValue)]")
        lines.append(String(format: "- 电量: %d%% (%@) | 健康度: %.1f%% (%d/%d mAh) | 循环: %d", s.battery.percent, s.battery.stateLabel, s.battery.healthPercent, s.battery.maxCapacityMah, s.battery.designCapacityMah, s.battery.cycleCount))
        lines.append(String(format: "- 电源: 适配器 %d W | 电压 %.2f V | 电流 %lld mA | 实时功率 %.2f W | 温度 %.1f °C%@", s.battery.adapterWatts, Double(s.battery.voltageMv) / 1000.0, s.battery.instantAmperageMa, s.battery.liveWatts, s.battery.tempC, s.battery.tempIsFallbackEstimate ? " (默认估值)" : ""))
        lines.append("- pmset 电池: lowpowermode=\(s.battery.batteryLowPowerMode), hibernatemode=\(s.battery.batteryHibernateMode), displaysleep=\(s.battery.batteryDisplaySleep), sleep=\(s.battery.batterySleep)")
        lines.append("")

        lines.append("## 5. 网络与无线 [\(s.network.health.rawValue)]")
        lines.append("- Wi-Fi (\(s.network.wifiInterface)): \(s.network.wifiStatus) | PHY=\(s.network.wifiPhyMode) | 信道=\(s.network.wifiChannel) | Tx=\(s.network.wifiTxRate) | 国家码=\(s.network.wifiCountryCode)")
        lines.append("- NullEthernet (\(s.network.ethInterface)): \(s.network.ethPresent ? (s.network.ethUp ? "在线" : "存在") : "未检测到")")
        lines.append("")

        lines.append("## 6. 蓝牙 [\(s.bluetooth.health.rawValue)]")
        lines.append("- 状态: \(s.bluetooth.powerOn ? "已开启" : "已关闭") | 固件: \(s.bluetooth.firmwareVersion) | 已连接设备: \(s.bluetooth.devices.filter { $0.connected }.map { $0.name }.joined(separator: ", "))")
        lines.append("")

        lines.append("## 7. 触控板与输入 [\(s.input.health.rawValue)]")
        lines.append("- I2C 触控板: \(s.input.vendorIdHex):\(s.input.productIdHex) | EventSystem=\(s.input.openedByEventSystem) | GPIO=\(s.input.gpioClass) (\(s.input.gpioMatched)) | PS2键盘=\(s.input.ps2KeyboardLoaded)")
        lines.append("")

        lines.append("## 8. 音频 [\(s.audio.health.rawValue)]")
        lines.append("- 驱动: \(s.audio.driverName) (layout-id=\(s.audio.layoutId)) | 默认输出: \(s.audio.defaultOutputName) | 默认输入: \(s.audio.defaultInputName)")
        lines.append("")

        lines.append("## 9. USB 与传感器 [\(s.usbSensors.health.rawValue)]")
        lines.append("- AppleSMC: \(s.usbSensors.smcAvailable ? "可用 (\(s.usbSensors.smcTotalKeys) keys)" : "不可用") | 风扇键: FNum=\(s.usbSensors.fanCount) | 环境光: \(s.usbSensors.ambientLightAvailable ? "chan0=\(s.usbSensors.ambientChan0)" : "无") | 合盖: \(s.usbSensors.lidAvailable ? (s.usbSensors.lidClosed ? "合盖" : "展开") : "未知")")
        lines.append("- USB 设备数: \(s.usbSensors.usbDevices.count) (\(s.usbSensors.usbDevices.map { $0.name }.joined(separator: ", "))) | 摄像头: \(s.usbSensors.cameraNames.isEmpty ? "未挂载/未插" : s.usbSensors.cameraNames.joined(separator: ", "))")
        lines.append("")

        lines.append("## 10. 引导、驱动与服务 [\(s.system.health.rawValue)]")
        lines.append("- 第三方 Kext 数: \(s.system.kexts.count)")
        lines.append("- LaunchDaemons: \(s.system.daemons.map { "\($0.label)=\($0.health.rawValue)" }.joined(separator: ", "))")
        lines.append("- Spotlight: /=\(s.system.spotlightRootStatus)\(s.system.spotlightTestVolStatus.isEmpty ? "" : ", TestVol=\(s.system.spotlightTestVolStatus)")")
        lines.append("- boot-args: \(s.system.bootArgsRedacted)")

        return lines.joined(separator: "\n")
    }
}
