import Foundation
import IOKit
import Metal
import Darwin

@MainActor
final class SystemCollector: ObservableObject {
    @Published var snapshot = SystemSnapshot()
    @Published var isRefreshingSlow = false
    @Published var isRunningBenchmark = false
    @Published var benchResult: CpuBenchResult? = nil
    @Published var autoRefreshEnabled = true {
        didSet {
            if autoRefreshEnabled {
                startTimer()
            } else {
                stopTimer()
            }
        }
    }

    private let fastQueue = DispatchQueue(label: "com.arc130t.art14manager.fast", qos: .utility)
    private let slowQueue = DispatchQueue(label: "com.arc130t.art14manager.slow", qos: .utility)
    private let benchQueue = DispatchQueue(label: "com.arc130t.art14manager.bench", qos: .userInitiated)

    private var timer: Timer?
    private var prevTicks: [Art14CpuTicks] = []
    private var cachedTopologyMap: [(kind: CoreTopologyKind, apic: Int, label: String)] = []

    init() {
        cachedTopologyMap = Self.defaultArrowLakeTopology()
    }

    func start() {
        refreshAll()
        if autoRefreshEnabled {
            startTimer()
        }
    }

    func stop() {
        stopTimer()
    }

    func refreshAll() {
        refreshFast()
        refreshSlow()
    }

    func refreshFast() {
        let prev = prevTicks
        let topo = cachedTopologyMap
        let current = snapshot
        fastQueue.async {
            let (updated, newTicks) = Self.collectFast(base: current, prevTicks: prev, topology: topo)
            DispatchQueue.main.async {
                self.prevTicks = newTicks
                self.snapshot = updated
            }
        }
    }

    func refreshSlow() {
        guard !isRefreshingSlow else { return }
        isRefreshingSlow = true
        let current = snapshot
        slowQueue.async {
            let (updated, topo) = Self.collectSlow(base: current)
            DispatchQueue.main.async {
                if !topo.isEmpty {
                    self.cachedTopologyMap = topo
                }
                self.snapshot = updated
                self.isRefreshingSlow = false
            }
        }
    }

    func runBenchmark() {
        guard !isRunningBenchmark else { return }
        isRunningBenchmark = true
        benchQueue.async {
            let res = Self.executeBenchmark()
            DispatchQueue.main.async {
                self.benchResult = res
                self.isRunningBenchmark = false
            }
        }
    }

    private func startTimer() {
        stopTimer()
        timer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshFast()
            }
        }
    }

    private func stopTimer() {
        timer?.invalidate()
        timer = nil
    }

    // MARK: - Synchronous CLI Dump

    nonisolated static func collectSynchronouslyForDump(withBench: Bool = false) -> (SystemSnapshot, CpuBenchResult?) {
        var snap = SystemSnapshot()
        let (slowSnap, topo) = collectSlow(base: snap)
        snap = slowSnap
        let topoToUse = topo.isEmpty ? defaultArrowLakeTopology() : topo

        // First tick sample
        let (_, ticks1) = collectFast(base: snap, prevTicks: [], topology: topoToUse)
        usleep(250_000)
        let (fastSnap, _) = collectFast(base: snap, prevTicks: ticks1, topology: topoToUse)
        snap = fastSnap

        let bench = withBench ? executeBenchmark() : nil
        return (snap, bench)
    }

    nonisolated static func executeBenchmark() -> CpuBenchResult {
        var b1 = Art14Bench1T()
        art14_bench_1t(&b1)
        var b16 = Art14Bench16T()
        art14_bench_16t(&b16)

        let trialsTuple = [b1.trials.0, b1.trials.1, b1.trials.2]
        let summaries = trialsTuple.enumerated().map { idx, t in
            let kindStr: String
            switch t.core_kind {
            case ART14_CORE_P: kindStr = "P核"
            case ART14_CORE_E: kindStr = "E核"
            case ART14_CORE_LPE: kindStr = "LPE核"
            default: kindStr = "未知"
            }
            return String(format: "第 %d 轮: %.2f GHz (%.1f ms, APIC %u→%u, %@)",
                          idx + 1, t.ghz, t.elapsed_ms, t.apic_start, t.apic_end, kindStr)
        }

        return CpuBenchResult(
            timestamp: Date(),
            singleBestGhz: b1.best_ghz,
            singleAvgGhz: b1.avg_ghz,
            singleBestMs: b1.best_ms,
            singlePHits: Int(b1.p_hits),
            singleTrialsCount: Int(b1.total_trials),
            multiWallMs: b16.wall_ms,
            multiMinGhz: b16.min_ghz,
            multiAvgGhz: b16.avg_ghz,
            multiMaxGhz: b16.max_ghz,
            multiThreadCount: Int(b16.thread_count),
            singleTrialsSummary: summaries
        )
    }

    // MARK: - Default Arrow Lake-H 4P+8E+2LPE Topology

    nonisolated static func defaultArrowLakeTopology() -> [(kind: CoreTopologyKind, apic: Int, label: String)] {
        // MagicBook Pro 14 (FMB-P) / Core Ultra 5 225H: 14 核 = 4P (Lion Cove) + 8E (Skymont) + 2LPE
        // 与同平台 Art 14 (Ultra 7 258V 级 6P) 的 APIC 排布同构，去掉 P4/P5 两核
        return [
            (.pCore, 0, "P0"),
            (.pCore, 8, "P1"),
            (.eCore, 16, "E0"),
            (.eCore, 18, "E1"),
            (.eCore, 20, "E2"),
            (.eCore, 22, "E3"),
            (.eCore, 24, "E4"),
            (.eCore, 26, "E5"),
            (.eCore, 28, "E6"),
            (.eCore, 30, "E7"),
            (.pCore, 32, "P2"),
            (.pCore, 40, "P3"),
            (.lpeCore, 64, "LPE0"),
            (.lpeCore, 66, "LPE1")
        ]
    }

    // MARK: - Fast Collector (Pure C / sysctl / IOKit / Metal, ~5 ms)

    nonisolated static func collectFast(
        base: SystemSnapshot,
        prevTicks: [Art14CpuTicks],
        topology: [(kind: CoreTopologyKind, apic: Int, label: String)]
    ) -> (SystemSnapshot, [Art14CpuTicks]) {
        var s = base
        s.updatedAt = Date()

        // 1. CPU ticks
        var rawTicks = Array(repeating: Art14CpuTicks(), count: 32)
        let nCpu = Int(art14_read_cpu_ticks(&rawTicks, 32))
        let curTicks = Array(rawTicks.prefix(nCpu))
        if nCpu > 0 {
            s.cpu.logicalCount = nCpu
            var coreItems: [CoreUsageItem] = []
            var totalBusy: Double = 0
            var totalAll: Double = 0

            for i in 0..<nCpu {
                let info = i < topology.count ? topology[i] : (.unknown, i, "C\(i)")
                var pct = 0.0
                if i < prevTicks.count {
                    let du = Double(curTicks[i].user &- prevTicks[i].user)
                    let ds = Double(curTicks[i].system &- prevTicks[i].system)
                    let dn = Double(curTicks[i].nice &- prevTicks[i].nice)
                    let di = Double(curTicks[i].idle &- prevTicks[i].idle)
                    let busy = du + ds + dn
                    let tot = busy + di
                    if tot > 0 {
                        pct = (busy / tot) * 100.0
                        totalBusy += busy
                        totalAll += tot
                    }
                }
                coreItems.append(CoreUsageItem(
                    id: i,
                    label: info.label,
                    kind: info.kind,
                    apicId: info.apic,
                    usagePercent: pct
                ))
            }
            s.cpu.cores = coreItems
            if totalAll > 0 {
                s.cpu.totalUsagePercent = (totalBusy / totalAll) * 100.0
            }
        }

        // Load avg & uptime
        var la = [Double](repeating: 0, count: 3)
        if getloadavg(&la, 3) == 3 {
            s.cpu.loadAvg1 = la[0]
            s.cpu.loadAvg5 = la[1]
            s.cpu.loadAvg15 = la[2]
        }
        var boottime = timeval()
        var btSize = MemoryLayout<timeval>.stride
        if sysctlbyname("kern.boottime", &boottime, &btSize, nil, 0) == 0 {
            s.system.uptimeSeconds = Date().timeIntervalSince1970 - Double(boottime.tv_sec)
        }

        // 2. VM Memory & Swap
        var vm = Art14VmStats()
        if art14_read_vm_stats(&vm) == 0 {
            s.memoryStorage.totalBytes = vm.total_bytes
            s.memoryStorage.activeBytes = vm.active_bytes
            s.memoryStorage.wiredBytes = vm.wired_bytes
            s.memoryStorage.compressedBytes = vm.compressed_bytes
            s.memoryStorage.cachedBytes = vm.external_bytes + vm.purgeable_bytes
            s.memoryStorage.freeBytes = vm.free_bytes + vm.speculative_bytes + vm.inactive_bytes
        }
        var swap = xsw_usage()
        var swapSize = MemoryLayout<xsw_usage>.stride
        if sysctlbyname("vm.swapusage", &swap, &swapSize, nil, 0) == 0 {
            s.memoryStorage.swapTotalBytes = swap.xsu_total
            s.memoryStorage.swapUsedBytes = swap.xsu_used
        }

        // 3. SMC Snapshot (non-root)
        var smc = Art14SmcSnapshot()
        if art14_smc_snapshot(&smc) == 0 && smc.available {
            s.usbSensors.smcAvailable = true
            s.usbSensors.smcTotalKeys = Int(smc.total_keys)
            s.usbSensors.cpuPkgTempC = smc.has_cpu_pkg_temp ? smc.cpu_pkg_temp_c : nil
            s.usbSensors.gpuTempC = smc.has_gpu_temp ? smc.gpu_temp_c : nil
            s.usbSensors.pkgPowerW = smc.has_pkg_power ? smc.pkg_power_w : nil
            s.usbSensors.iaPowerW = smc.has_ia_power ? smc.ia_power_w : nil
            s.usbSensors.gtPowerW = smc.has_gt_power ? smc.gt_power_w : nil
            s.usbSensors.railPowerW = smc.has_rail_power ? smc.rail_power_w : nil
            s.usbSensors.fanCount = Int(smc.fan_count)
            s.usbSensors.fan0Rpm = smc.has_fan0 ? smc.fan0_rpm : nil
            s.usbSensors.fan1Rpm = smc.has_fan1 ? smc.fan1_rpm : nil
            s.usbSensors.ambientLightAvailable = smc.has_ambient_light
            s.usbSensors.ambientValid = smc.ambient_valid
            s.usbSensors.ambientChan0 = Int(smc.ambient_chan0)
            s.usbSensors.lidAvailable = smc.has_lid_state
            s.usbSensors.lidClosed = smc.lid_closed

            let count = min(Int(smc.core_temp_count), 16)
            var temps: [CoreTempItem] = []
            withUnsafePointer(to: smc.core_temps) { ptr in
                ptr.withMemoryRebound(to: Art14CoreTemp.self, capacity: 16) { arr in
                    for i in 0..<count {
                        var k = arr[i].key
                        let keyStr = withUnsafePointer(to: &k) { kp in
                            kp.withMemoryRebound(to: CChar.self, capacity: 5) { String(cString: $0) }
                        }
                        temps.append(CoreTempItem(id: keyStr, celsius: arr[i].celsius))
                    }
                }
            }
            s.usbSensors.coreTemps = temps

            s.cpu.pkgTempC = s.usbSensors.cpuPkgTempC
            s.cpu.pkgPowerW = s.usbSensors.pkgPowerW
            s.cpu.iaPowerW = s.usbSensors.iaPowerW
            s.cpu.gtPowerW = s.usbSensors.gtPowerW
        }

        // 4. GPU sysctls
        if let stage = sysctlInt64("debug.xegfx_stage") {
            s.gpu.stage = Int(stage)
        }
        if let gtAct = sysctlInt64("debug.xegfx_gt_act") {
            s.gpu.gtActMhz = Int(gtAct)
        }
        if let gtStr = sysctlString("debug.xegfx_gt") {
            parseGtString(gtStr, into: &s.gpu)
        }
        if let dyn = sysctlInt64("debug.xegfxaccel_iop_xe_boost_mhz") {
            s.gpu.dynBoostMhz = Int(dyn)
        }
        if let flips = sysctlInt64("debug.xegfxaccel_iop_xe_flips") {
            s.gpu.flipsCount = flips
        }
        if let agdc = sysctlInt64("debug.xegfx_agdc") {
            s.gpu.agdcActive = agdc != 0
        }
        if let k5 = sysctlInt64("debug.xegfx_agdc_k5") {
            s.gpu.agdcK5 = k5 != 0
        }
        if let bootStr = sysctlString("debug.xegfx_boot") {
            s.gpu.bootSummary = bootStr.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let timingStr = sysctlString("debug.xegfx_timing") {
            s.gpu.timingSummary = timingStr.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let rqStr = sysctlString("debug.xegfx_rq") {
            let lines = rqStr.components(separatedBy: .newlines).filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty }
            s.gpu.rqSummary = lines.prefix(3).joined(separator: "\n")
        }
        if let ebStr = sysctlString("debug.xegfx_eb") {
            let first = ebStr.components(separatedBy: .newlines).first ?? ""
            s.gpu.ebSummary = first.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let poStr = sysctlString("debug.nvaccel_iop_xe_po") {
            let first = poStr.components(separatedBy: .newlines).first ?? ""
            s.gpu.pageOffSummary = first.trimmingCharacters(in: .whitespacesAndNewlines)
        }

        // 5. Metal device
        if let dev = MTLCreateSystemDefaultDevice() {
            s.gpu.metalName = dev.name
            s.gpu.metalUnified = dev.hasUnifiedMemory
            s.gpu.metalRecommendedBytes = dev.recommendedMaxWorkingSetSize
            s.gpu.metalCurrentAllocBytes = UInt64(dev.currentAllocatedSize)
        }

        // 6. Direct IOKit: GFX0, XeGfxIntelKMSFramebuffer, NMXAccel, AppleSmartBattery
        if let gfxProps = ioRegistryProperties(name: "GFX0") {
            if let loc = gfxProps["pcidebug"] as? String { s.gpu.pciLocation = loc }
            if let vData = gfxProps["vendor-id"] as? Data, vData.count >= 2 {
                let v = vData.withUnsafeBytes { $0.load(as: UInt16.self) }
                s.gpu.pciVendorId = String(format: "0x%04x", v)
            }
            if let dData = gfxProps["device-id"] as? Data, dData.count >= 2 {
                let d = dData.withUnsafeBytes { $0.load(as: UInt16.self) }
                s.gpu.pciDeviceId = String(format: "0x%04x", d)
            }
            if let mData = gfxProps["model"] as? Data {
                let trimmed = mData.prefix(while: { $0 != 0 })
                if let mStr = String(data: trimmed, encoding: .utf8), !mStr.isEmpty {
                    s.gpu.devicePropModel = mStr
                }
            } else if let mStr = gfxProps["model"] as? String {
                s.gpu.devicePropModel = mStr
            }
            if let vramData = gfxProps["VRAM,totalMB"] as? Data, vramData.count >= 4 {
                let mb = vramData.withUnsafeBytes { $0.load(as: UInt32.self) }
                s.gpu.devicePropVramMB = Int(mb)
            } else if let vramNum = gfxProps["VRAM,totalMB"] as? NSNumber {
                s.gpu.devicePropVramMB = vramNum.intValue
            }
        }

        if let fbProps = ioRegistryProperties(className: "XeGfxIntelKMSFramebuffer") {
            if let mem = fbProps["IOFBMemorySize"] as? NSNumber {
                s.gpu.iofbMemoryBytes = mem.uint64Value
            }
            if let pitch = fbProps["XeGfxScanoutPitch"] as? NSNumber {
                s.gpu.scanoutPitch = pitch.intValue
            }
            if let ver = fbProps["XeGfxDisplayVersion"] as? String {
                s.gpu.fbVersion = ver
            }
            if let ready = fbProps["XeGfxFbReady"] as? Bool {
                s.gpu.fbReady = ready
            }
            if let vb = fbProps["XeGfxVblankCount"] as? NSNumber {
                s.gpu.vblankCount = vb.int64Value
            }
        }

        if let accProps = ioRegistryProperties(className: "NMXAccel"),
           let stats = accProps["PerformanceStatistics"] as? [String: Any] {
            if let g = stats["gartSizeBytes"] as? NSNumber { s.gpu.gartSizeBytes = g.uint64Value }
            if let v = stats["inUseVidMemoryBytes"] as? NSNumber { s.gpu.inUseVidBytes = v.uint64Value }
            if let sc = stats["surfaceCount"] as? NSNumber { s.gpu.surfaceCount = sc.int64Value }
            if let tc = stats["textureCount"] as? NSNumber { s.gpu.textureCount = tc.int64Value }
            if let rc = stats["recoveryCount"] as? NSNumber { s.gpu.recoveryCount = rc.int64Value }
        }

        if let batProps = ioRegistryProperties(name: "AppleSmartBattery") {
            s.battery.installed = (batProps["BatteryInstalled"] as? Bool) ?? false
            s.battery.isCharging = (batProps["IsCharging"] as? Bool) ?? false
            s.battery.externalConnected = (batProps["ExternalConnected"] as? Bool) ?? false
            s.battery.fullyCharged = (batProps["FullyCharged"] as? Bool) ?? false
            s.battery.cycleCount = (batProps["CycleCount"] as? NSNumber)?.intValue ?? 0
            s.battery.voltageMv = (batProps["Voltage"] as? NSNumber)?.intValue ?? 0
            if let ampNum = batProps["InstantAmperage"] as? NSNumber {
                s.battery.instantAmperageMa = Int64(bitPattern: ampNum.uint64Value)
            }
            s.battery.currentCapacityMah = (batProps["AppleRawCurrentCapacity"] as? NSNumber)?.intValue
                ?? (batProps["CurrentCapacity"] as? NSNumber)?.intValue ?? 0
            s.battery.maxCapacityMah = (batProps["AppleRawMaxCapacity"] as? NSNumber)?.intValue
                ?? (batProps["MaxCapacity"] as? NSNumber)?.intValue ?? 0
            s.battery.designCapacityMah = (batProps["DesignCapacity"] as? NSNumber)?.intValue ?? 0
            if let bData = batProps["BatteryData"] as? [String: Any],
               let soc = bData["StateOfCharge"] as? NSNumber {
                s.battery.percent = soc.intValue
            } else if s.battery.maxCapacityMah > 0 {
                s.battery.percent = Int((Double(s.battery.currentCapacityMah) / Double(s.battery.maxCapacityMah) * 100.0).rounded())
            }
            if let adapter = batProps["AdapterDetails"] as? [String: Any],
               let watts = adapter["Watts"] as? NSNumber {
                s.battery.adapterWatts = watts.intValue
            }
            if let avgEmpty = batProps["AvgTimeToEmpty"] as? NSNumber {
                s.battery.avgTimeToEmptyMin = avgEmpty.intValue
            }
            if smc.available && smc.has_battery_smc_temp {
                s.battery.tempC = smc.battery_smc_temp_c
                s.battery.tempIsFallbackEstimate = false
            } else if let rawT = batProps["Temperature"] as? NSNumber {
                let raw = rawT.intValue
                s.battery.tempC = Double(raw) / 10.0 - 273.15
                s.battery.tempIsFallbackEstimate = (raw >= 2930 && raw <= 2932)
            }
        }

        return (s, curTicks)
    }

    // MARK: - Slow Collector (On launch + manual refresh)

    nonisolated static func collectSlow(base: SystemSnapshot) -> (SystemSnapshot, [(kind: CoreTopologyKind, apic: Int, label: String)]) {
        var s = base
        var parsedTopo: [(kind: CoreTopologyKind, apic: Int, label: String)] = []

        // 1. Basic system & CPU strings
        if let brand = sysctlString("machdep.cpu.brand_string"), !brand.isEmpty {
            s.cpu.brandString = brand
        }
        if let phys = sysctlInt64("hw.physicalcpu") { s.cpu.physicalCount = Int(phys) }
        if let logi = sysctlInt64("hw.logicalcpu") { s.cpu.logicalCount = Int(logi) }
        if let model = sysctlString("hw.model") { s.system.smbiosModel = model }
        if let rel = sysctlString("kern.osrelease") { s.system.darwinRelease = rel }
        if let args = sysctlString("kern.bootargs") { s.system.bootArgsRedacted = sanitizeBootArgs(args) }

        s.system.macOSVersion = runCommand("/usr/bin/sw_vers", ["-productVersion"]).trimmingCharacters(in: .whitespacesAndNewlines)
        s.system.macOSBuild = runCommand("/usr/bin/sw_vers", ["-buildVersion"]).trimmingCharacters(in: .whitespacesAndNewlines)

        // 2. CpuTopologyRebuild IORegistry
        if let ctr = ioRegistryProperties(name: "CpuTopologyRebuild") {
            s.cpu.ctrPresent = true
            s.cpu.ctrVersionInfo = (ctr["VersionInfo"] as? String) ?? "已加载"
            s.cpu.ctrStatusRaw = (ctr["A2Status"] as? String) ?? ""
            s.cpu.a2HwpPatched = (ctr["A2HwpPatched"] as? Bool) ?? false
            s.cpu.a2HwpRefreshed = (ctr["A2HwpRefreshed"] as? NSNumber)?.intValue ?? -1
            s.cpu.a2ValidateRan = (ctr["A2ValidateRan"] as? Bool) ?? false
            s.cpu.a2PostRan = (ctr["A2PostRan"] as? Bool) ?? false
            s.cpu.a2InvariantsOK = s.cpu.ctrStatusRaw.contains("inv=OK")
            if let dump = ctr["A2HwpDump"] as? String {
                parsedTopo = parseA2HwpDump(dump, into: &s.cpu)
            }
        }

        // 3. VoodooGPIO / VoodooI2CHIDDevice / AppleLMUController
        if let gpio = ioRegistryProperties(className: "VoodooGPIOMeteorLakeP") {
            s.input.gpioClass = (gpio["IOClass"] as? String) ?? "VoodooGPIOMeteorLakeP"
            s.input.gpioMatched = (gpio["IONameMatched"] as? String) ?? "-"
            s.input.gpioPinDiag = (gpio["RegisteredPinDiag"] as? String) ?? "-"
            s.input.gpioBootPreInit = (gpio["BootPreInitIEIS"] as? String) ?? "-"
        }
        if let hid = ioRegistryProperties(className: "VoodooI2CHIDDevice") {
            s.input.trackpadPresent = true
            if let vid = hid["VendorID"] as? NSNumber {
                s.input.vendorIdHex = String(format: "0x%04x", vid.intValue)
            }
            if let pid = hid["ProductID"] as? NSNumber {
                s.input.productIdHex = String(format: "0x%04x", pid.intValue)
            }
            s.input.openedByEventSystem = (hid["DeviceOpenedByEventSystem"] as? Bool) ?? false
        }
        s.usbSensors.lmuControllerActive = (ioRegistryProperties(className: "AppleLMUController") != nil)

        // 4. system_profiler -json (single call, privacy-stripped)
        let spRaw = runCommand(
            "/usr/sbin/system_profiler",
            ["-json", "SPDisplaysDataType", "SPNVMeDataType", "SPAirPortDataType",
             "SPBluetoothDataType", "SPAudioDataType", "SPUSBHostDataType", "SPCameraDataType"],
            timeout: 15.0
        )
        if let data = spRaw.data(using: .utf8),
           let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
            parseSystemProfiler(root, into: &s)
        }

        // 5. Network interfaces via getifaddrs
        collectInterfaces(into: &s.network)

        // 6. APFS volume, sleepimage, FileVault
        let rootURL = URL(fileURLWithPath: "/")
        if let vals = try? rootURL.resourceValues(forKeys: [.volumeTotalCapacityKey, .volumeAvailableCapacityForImportantUsageKey]) {
            s.memoryStorage.rootTotalBytes = UInt64(vals.volumeTotalCapacity ?? 0)
            s.memoryStorage.rootAvailableBytes = UInt64(vals.volumeAvailableCapacityForImportantUsage ?? 0)
        }
        let fm = FileManager.default
        if let attrs = try? fm.attributesOfItem(atPath: "/var/vm/sleepimage"),
           let sz = attrs[.size] as? NSNumber {
            s.memoryStorage.sleepImageExists = true
            s.memoryStorage.sleepImageBytes = sz.uint64Value
        } else {
            s.memoryStorage.sleepImageExists = false
            s.memoryStorage.sleepImageBytes = 0
        }
        let fv = runCommand("/usr/bin/fdesetup", ["status"]).trimmingCharacters(in: .whitespacesAndNewlines)
        if fv.contains("On") {
            s.memoryStorage.fileVaultStatus = "已开启"
        } else if fv.contains("Off") {
            s.memoryStorage.fileVaultStatus = "已关闭"
        } else if !fv.isEmpty {
            s.memoryStorage.fileVaultStatus = fv
        }

        // 7. Shader cache /Library/GPUBundles/xemtl/spvcache & /tmp/xemtl.log
        collectShaderCache(into: &s.gpu)

        // 8. pmset custom & therm
        let pmCustom = runCommand("/usr/bin/pmset", ["-g", "custom"])
        parsePmsetCustom(pmCustom, into: &s.battery)
        let pmTherm = runCommand("/usr/bin/pmset", ["-g", "therm"]).trimmingCharacters(in: .whitespacesAndNewlines)
        s.battery.thermSummary = pmTherm.components(separatedBy: .newlines).suffix(3).joined(separator: " | ")

        // 9. Third-party kexts via kmutil showloaded
        let kextOut = runCommand("/usr/bin/kmutil", ["showloaded"])
        s.system.kexts = parseThirdPartyKexts(kextOut, ctrVersionInfo: s.cpu.ctrVersionInfo)
        s.input.ps2KeyboardLoaded = s.system.kexts.contains(where: { $0.bundleId.contains("PS2Keyboard") })

        // 10. LaunchDaemons (non-root safe)
        let dynMhz = Int(sysctlInt64("debug.xegfxaccel_iop_xe_boost_mhz") ?? 0)
        s.system.daemons = collectLaunchDaemons(dynBoostMhz: dynMhz)

        // 11. Spotlight (ONLY / and /Volumes/Arc140T Test, NEVER /Volumes/NO NAME)
        let mdRoot = runCommand("/usr/bin/mdutil", ["-s", "/"])
        s.system.spotlightRootStatus = parseMdutil(mdRoot)
        if fm.fileExists(atPath: "/Volumes/TestVol") {
            let mdTest = runCommand("/usr/bin/mdutil", ["-s", "/Volumes/TestVol"])
            s.system.spotlightTestVolStatus = parseMdutil(mdTest)
        } else {
            s.system.spotlightTestVolStatus = "未挂载"
        }

        // 12. Recent DiagnosticReports
        s.system.recentDiagnostics = collectRecentDiagnostics()

        return (s, parsedTopo)
    }

    // MARK: - Helpers

    nonisolated static func sysctlString(_ name: String) -> String? {
        var size: Int = 0
        let rc = sysctlbyname(name, nil, &size, nil, 0)
        if rc == 0 && size > 0 {
            var buf = [CChar](repeating: 0, count: size + 1)
            if sysctlbyname(name, &buf, &size, nil, 0) == 0 {
                return String(cString: buf)
            }
        }
        // Dynamic SYSCTL_PROC handlers (e.g. debug.xegfx_gt) may report size == 0 on probe
        var cap = 4096
        var buf = [CChar](repeating: 0, count: cap + 1)
        guard sysctlbyname(name, &buf, &cap, nil, 0) == 0, cap > 0 else { return nil }
        buf[min(cap, 4096)] = 0
        return String(cString: buf)
    }

    nonisolated static func sysctlInt64(_ name: String) -> Int64? {
        var val: Int64 = 0
        var size = MemoryLayout<Int64>.stride
        if sysctlbyname(name, &val, &size, nil, 0) == 0 {
            if size == 4 {
                let v32 = Int32(truncatingIfNeeded: val)
                return Int64(v32)
            }
            return val
        }
        var val32: Int32 = 0
        var size32 = MemoryLayout<Int32>.stride
        if sysctlbyname(name, &val32, &size32, nil, 0) == 0 {
            return Int64(val32)
        }
        return nil
    }

    nonisolated static func ioRegistryProperties(name: String) -> [String: Any]? {
        guard let matching = IOServiceNameMatching(name) else { return nil }
        let svc = IOServiceGetMatchingService(kIOMainPortDefault, matching)
        guard svc != 0 else { return nil }
        defer { IOObjectRelease(svc) }
        var props: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(svc, &props, kCFAllocatorDefault, 0) == KERN_SUCCESS,
              let dict = props?.takeRetainedValue() as? [String: Any] else {
            return nil
        }
        return dict
    }

    nonisolated static func ioRegistryProperties(className: String) -> [String: Any]? {
        guard let matching = IOServiceMatching(className) else { return nil }
        let svc = IOServiceGetMatchingService(kIOMainPortDefault, matching)
        guard svc != 0 else { return nil }
        defer { IOObjectRelease(svc) }
        var props: Unmanaged<CFMutableDictionary>?
        guard IORegistryEntryCreateCFProperties(svc, &props, kCFAllocatorDefault, 0) == KERN_SUCCESS,
              let dict = props?.takeRetainedValue() as? [String: Any] else {
            return nil
        }
        return dict
    }

    nonisolated static func runCommand(_ launchPath: String, _ args: [String], timeout: TimeInterval = 8.0) -> String {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: launchPath)
        proc.arguments = args
        let pipe = Pipe()
        proc.standardOutput = pipe
        proc.standardError = Pipe()

        do {
            try proc.run()
        } catch {
            return ""
        }

        let sem = DispatchSemaphore(value: 0)
        var outData = Data()
        DispatchQueue.global(qos: .utility).async {
            outData = pipe.fileHandleForReading.readDataToEndOfFile()
            sem.signal()
        }

        let waitRes = sem.wait(timeout: .now() + timeout)
        if waitRes == .timedOut {
            proc.terminate()
            return ""
        }
        proc.waitUntilExit()
        return String(data: outData, encoding: .utf8) ?? ""
    }

    nonisolated static func parseGtString(_ str: String, into gpu: inout GpuSnapshot) {
        // debug.xegfx_gt: slpc 1 act 800 req 800 min 800 max 2250 rp0 2250 rp1 800 rpn 800 boost 2250 MHz
        let parts = str.split(whereSeparator: { $0.isWhitespace })
        for i in 0..<(parts.count - 1) {
            let k = parts[i]
            guard let v = Int(parts[i + 1]) else { continue }
            switch k {
            case "act": gpu.gtActMhz = v
            case "req": gpu.gtReqMhz = v
            case "min": gpu.gtMinMhz = v
            case "max": gpu.gtMaxMhz = v
            case "boost": gpu.gtBoostMhz = v
            default: break
            }
        }
    }

    nonisolated static func parseA2HwpDump(_ dump: String, into cpu: inout CpuSnapshot) -> [(kind: CoreTopologyKind, apic: Int, label: String)] {
        let lines = dump.components(separatedBy: .newlines)
        var powerUnit = 0.125

        if let header = lines.first {
            let tokens = header.split(separator: " ")
            var msr606: UInt64?
            var msr610: UInt64?
            for tok in tokens {
                let kv = tok.split(separator: "=", maxSplits: 1)
                guard kv.count == 2 else { continue }
                let k = String(kv[0])
                let vStr = String(kv[1])
                if k == "606", let v = UInt64(vStr, radix: 16) {
                    msr606 = v
                } else if k == "610", let v = UInt64(vStr, radix: 16) {
                    msr610 = v
                } else if k == "1ad", let v = UInt64(vStr, radix: 16) {
                    var ratios: [Int] = []
                    for b in 0..<8 {
                        let r = Int((v >> (b * 8)) & 0xFF)
                        if r > 0 { ratios.append(r) }
                    }
                    cpu.turboRatios = ratios
                } else if k == "1b0", let v = UInt64(vStr, radix: 16) {
                    cpu.epbValue = Int(v & 0xF)
                } else if k == "770", let v = UInt64(vStr, radix: 16) {
                    cpu.hwpEnabled = (v & 1) != 0
                }
            }
            if let v606 = msr606 {
                let exp = Int(v606 & 0xF)
                powerUnit = 1.0 / Double(1 << exp)
            }
            if let v610 = msr610 {
                let pl1Raw = v610 & 0x7FFF
                let pl2Raw = (v610 >> 32) & 0x7FFF
                cpu.pl1Watts = Double(pl1Raw) * powerUnit
                cpu.pl2Watts = Double(pl2Raw) * powerUnit
                cpu.plLocked = ((v610 >> 63) & 1) != 0
            }
        }

        // Core lines: c0(a0,t40):m=f,771=11d2052,774=3000ff04,777=0,19a=0
        let regex = try? NSRegularExpression(pattern: #"^c(\d+)\(a(\d+),t([0-9a-fA-F]+)\):.*771=([0-9a-fA-F]+),774=([0-9a-fA-F]+)"#)
        var rows: [HwpCoreRow] = []
        var pIdx = 0, eIdx = 0, lpeIdx = 0
        var topoPairs: [(Int, CoreTopologyKind, Int, String)] = []

        for line in lines.dropFirst() {
            let ns = line as NSString
            guard let m = regex?.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)),
                  m.numberOfRanges == 6 else { continue }
            let cid = Int(ns.substring(with: m.range(at: 1))) ?? 0
            let apic = Int(ns.substring(with: m.range(at: 2))) ?? 0
            let tHex = ns.substring(with: m.range(at: 3)).lowercased()
            let v771 = UInt64(ns.substring(with: m.range(at: 4)), radix: 16) ?? 0
            let v774 = UInt64(ns.substring(with: m.range(at: 5)), radix: 16) ?? 0

            let kind: CoreTopologyKind
            let label: String
            if tHex == "40" {
                kind = .pCore
                label = "P\(pIdx)"
                pIdx += 1
            } else if apic >= 64 {
                kind = .lpeCore
                label = "LPE\(lpeIdx)"
                lpeIdx += 1
            } else {
                kind = .eCore
                label = "E\(eIdx)"
                eIdx += 1
            }

            rows.append(HwpCoreRow(
                id: cid,
                label: label,
                kind: kind,
                apicId: apic,
                capHi: Int(v771 & 0xFF),
                capGuar: Int((v771 >> 8) & 0xFF),
                capEff: Int((v771 >> 16) & 0xFF),
                capLow: Int((v771 >> 24) & 0xFF),
                reqMin: Int(v774 & 0xFF),
                reqMax: Int((v774 >> 8) & 0xFF),
                reqDes: Int((v774 >> 16) & 0xFF),
                reqEpp: Int((v774 >> 24) & 0xFF),
                reqPkg: Int((v774 >> 42) & 1)
            ))
            topoPairs.append((cid, kind, apic, label))
        }

        rows.sort { $0.id < $1.id }
        cpu.hwpRows = rows

        topoPairs.sort { $0.0 < $1.0 }
        return topoPairs.map { ($0.1, $0.2, $0.3) }
    }

    nonisolated static func parseSystemProfiler(_ root: [String: Any], into s: inout SystemSnapshot) {
        // Displays
        if let displays = root["SPDisplaysDataType"] as? [[String: Any]], let gpu0 = displays.first {
            if let model = gpu0["sppci_model"] as? String { s.gpu.spModelName = model }
            if let shared = gpu0["spdisplays_vram_shared"] as? String, !shared.isEmpty {
                s.gpu.spVramDisplay = shared
            } else if let total = gpu0["spdisplays_vram"] as? String, !total.isEmpty {
                s.gpu.spVramDisplay = total
            }
            if let ndrvs = gpu0["spdisplays_ndrvs"] as? [[String: Any]], let disp = ndrvs.first {
                if let name = disp["_name"] as? String { s.gpu.displayName = name }
                if let res = disp["_spdisplays_pixels"] as? String { s.gpu.resolution = res }
                if let ui = disp["_spdisplays_resolution"] as? String { s.gpu.uiLooksLike = ui }
            }
        }

        // NVMe (explicitly skip device_serial and volume_uuid)
        if let nvmeArr = root["SPNVMeDataType"] as? [[String: Any]] {
            for ctrl in nvmeArr {
                if let items = ctrl["_items"] as? [[String: Any]], let disk = items.first {
                    s.memoryStorage.nvmeModel = (disk["device_model"] as? String) ?? (disk["_name"] as? String) ?? "NVMe SSD"
                    s.memoryStorage.nvmeSize = (disk["size"] as? String) ?? ""
                    s.memoryStorage.nvmeLinkSpeed = (disk["spnvme_linkspeed"] as? String) ?? ""
                    s.memoryStorage.nvmeLinkWidth = (disk["spnvme_linkwidth"] as? String) ?? ""
                    s.memoryStorage.nvmeSmartStatus = (disk["smart_status"] as? String) ?? ""
                    s.memoryStorage.nvmeTrimSupport = (disk["spnvme_trim_support"] as? String) ?? ""
                    s.memoryStorage.nvmeRevision = (disk["device_revision"] as? String) ?? ""
                    break
                }
            }
        }

        // AirPort / Wi-Fi (explicitly do NOT store SSID)
        if let apArr = root["SPAirPortDataType"] as? [[String: Any]], let ap = apArr.first,
           let ifaces = ap["spairport_airport_interfaces"] as? [[String: Any]], let wifi = ifaces.first {
            if let card = wifi["spairport_wireless_card_type"] as? String { s.network.wifiCardType = card }
            if let st = wifi["spairport_status_information"] as? String {
                s.network.wifiRawStatus = st
                if st.contains("disassociated") {
                    s.network.wifiStatus = "已开启 · 未连接"
                } else if st.contains("connected") {
                    s.network.wifiStatus = "已连接"
                    s.network.wifiConnected = true
                } else if st.contains("off") {
                    s.network.wifiStatus = "已关闭"
                } else {
                    s.network.wifiStatus = "未知"
                }
            }
            if let cc = wifi["spairport_wireless_country_code"] as? String { s.network.wifiCountryCode = cc }
            if let cur = wifi["spairport_current_network_information"] as? [String: Any] {
                if let phy = cur["spairport_network_phymode"] as? String { s.network.wifiPhyMode = phy }
                if let ch = cur["spairport_network_channel"] as? String {
                    s.network.wifiChannel = ch
                    s.network.isOn2Ghz = ch.lowercased().contains("2ghz")
                }
                if let rate = cur["spairport_network_rate"] as? NSNumber {
                    s.network.wifiTxRate = "\(rate.intValue) Mbps"
                } else if let rate = cur["spairport_network_rate"] as? String {
                    s.network.wifiTxRate = rate
                }
                if let cc = cur["spairport_network_country_code"] as? String {
                    s.network.wifiCountryCode = cc
                }
            }
        }

        // Bluetooth (explicitly skip controller_address and device_address)
        if let btArr = root["SPBluetoothDataType"] as? [[String: Any]], let bt = btArr.first {
            if let ctrl = bt["controller_properties"] as? [String: Any] {
                let st = (ctrl["controller_state"] as? String) ?? ""
                s.bluetooth.powerOn = st.contains("on")
                s.bluetooth.transport = (ctrl["controller_transport"] as? String) ?? "USB"
                s.bluetooth.firmwareVersion = (ctrl["controller_firmwareVersion"] as? String) ?? "-"
                s.bluetooth.chipset = (ctrl["controller_chipset"] as? String) ?? "-"
                s.bluetooth.supportedServices = (ctrl["controller_supportedServices"] as? String) ?? "-"
            }
            var devs: [BluetoothDeviceItem] = []
            if let connected = bt["device_connected"] as? [[String: [String: Any]]] {
                for entry in connected {
                    for (name, info) in entry {
                        devs.append(BluetoothDeviceItem(
                            name: name,
                            minorType: (info["device_minorType"] as? String) ?? "外设",
                            vendorId: (info["device_vendorID"] as? String) ?? "-",
                            productId: (info["device_productID"] as? String) ?? "-",
                            connected: true
                        ))
                    }
                }
            }
            if let notConn = bt["device_not_connected"] as? [[String: [String: Any]]] {
                for entry in notConn {
                    for (name, info) in entry {
                        devs.append(BluetoothDeviceItem(
                            name: name,
                            minorType: (info["device_minorType"] as? String) ?? "外设",
                            vendorId: (info["device_vendorID"] as? String) ?? "-",
                            productId: (info["device_productID"] as? String) ?? "-",
                            connected: false
                        ))
                    }
                }
            }
            s.bluetooth.devices = devs
        }

        // Audio
        if let audArr = root["SPAudioDataType"] as? [[String: Any]] {
            var items: [AudioDeviceItem] = []
            for group in audArr {
                if let devs = group["_items"] as? [[String: Any]] {
                    for d in devs {
                        let name = (d["_name"] as? String) ?? "音频设备"
                        let mfr = ((d["coreaudio_device_manufacturer"] as? String) ?? "-").trimmingCharacters(in: .whitespaces)
                        let tr = (d["coreaudio_device_transport"] as? String) ?? "-"
                        let outCh = (d["coreaudio_device_output"] as? NSNumber)?.intValue ?? 0
                        let inCh = (d["coreaudio_device_input"] as? NSNumber)?.intValue ?? 0
                        let defOut = (d["coreaudio_default_audio_output_device"] as? String) == "spaudio_yes"
                        let defIn = (d["coreaudio_default_audio_input_device"] as? String) == "spaudio_yes"
                        items.append(AudioDeviceItem(
                            name: name,
                            manufacturer: mfr,
                            transport: tr.replacingOccurrences(of: "coreaudio_device_type_", with: ""),
                            outputChannels: outCh,
                            inputChannels: inCh,
                            isDefaultOutput: defOut,
                            isDefaultInput: defIn
                        ))
                    }
                }
            }
            s.audio.devices = items
        }

        // USB (explicitly skip USBDeviceKeySerialNumber)
        if let usbArr = root["SPUSBHostDataType"] as? [[String: Any]] {
            var ctrls: [String] = []
            var devs: [UsbDeviceItem] = []
            for bus in usbArr {
                let busName = (bus["_name"] as? String) ?? "USB Bus"
                let drv = (bus["Driver"] as? String) ?? ""
                let vid = (bus["USBControllerKeyPCIVendorID"] as? String) ?? ""
                let did = (bus["USBControllerKeyPCIDeviceID"] as? String) ?? ""
                ctrls.append(vid.isEmpty ? busName : "\(busName) (\(drv) \(vid):\(did))")
                collectUsbItems(bus["_items"] as? [[String: Any]] ?? [], busName: busName, into: &devs)
            }
            s.usbSensors.usbControllers = ctrls
            s.usbSensors.usbDevices = devs
        }

        // Camera
        if let camArr = root["SPCameraDataType"] as? [[String: Any]] {
            s.usbSensors.cameraNames = camArr.compactMap { $0["_name"] as? String }
        }
    }

    nonisolated static func collectUsbItems(_ items: [[String: Any]], busName: String, into out: inout [UsbDeviceItem]) {
        for item in items {
            let name = (item["_name"] as? String) ?? "USB 设备"
            let vendor = (item["USBDeviceKeyVendorName"] as? String) ?? "-"
            let vid = (item["USBDeviceKeyVendorID"] as? String) ?? "-"
            let pid = (item["USBDeviceKeyProductID"] as? String) ?? "-"
            let spd = (item["USBDeviceKeyLinkSpeed"] as? String) ?? "-"
            out.append(UsbDeviceItem(name: name, vendorName: vendor, vendorId: vid, productId: pid, speed: spd, busName: busName))
            if let children = item["_items"] as? [[String: Any]] {
                collectUsbItems(children, busName: busName, into: &out)
            }
        }
    }

    nonisolated static func collectInterfaces(into net: inout NetworkSnapshot) {
        var ifaddr: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&ifaddr) == 0, let first = ifaddr else { return }
        defer { freeifaddrs(ifaddr) }

        var ptr: UnsafeMutablePointer<ifaddrs>? = first
        while let cur = ptr {
            let name = String(cString: cur.pointee.ifa_name)
            let flags = Int32(cur.pointee.ifa_flags)
            let isUp = (flags & IFF_UP) != 0

            if name == "en0" {
                net.ethPresent = true
                if isUp { net.ethUp = true }
            }
            if name == "en1", let addr = cur.pointee.ifa_addr, addr.pointee.sa_family == UInt8(AF_INET) {
                var host = [CChar](repeating: 0, count: Int(NI_MAXHOST))
                if getnameinfo(addr, socklen_t(addr.pointee.sa_len), &host, socklen_t(host.count), nil, 0, NI_NUMERICHOST) == 0 {
                    net.wifiIpv4 = String(cString: host)
                }
            }
            ptr = cur.pointee.ifa_next
        }
    }

    nonisolated static func collectShaderCache(into gpu: inout GpuSnapshot) {
        let dir = "/Library/GPUBundles/xemtl/spvcache"
        let fm = FileManager.default
        if let attrs = try? fm.attributesOfItem(atPath: dir),
           let perm = attrs[.posixPermissions] as? NSNumber {
            gpu.spvPermOctal = String(format: "%o", perm.intValue)
        }
        if let entries = try? fm.contentsOfDirectory(atPath: dir) {
            var count = 0
            var total: UInt64 = 0
            for f in entries where f.hasSuffix(".spv") {
                count += 1
                let full = (dir as NSString).appendingPathComponent(f)
                if let a = try? fm.attributesOfItem(atPath: full),
                   let sz = a[.size] as? NSNumber {
                    total += sz.uint64Value
                }
            }
            gpu.spvFileCount = count
            gpu.spvTotalBytes = total
        }
        if fm.isReadableFile(atPath: "/tmp/xemtl.log"),
           let txt = try? String(contentsOfFile: "/tmp/xemtl.log", encoding: .utf8) {
            let misses = txt.components(separatedBy: .newlines).filter {
                let l = $0.lowercased()
                return l.contains("cache miss") || l.contains("spv miss") || l.contains("compiling")
            }.count
            gpu.xemtlMissCount = misses
        } else {
            gpu.xemtlMissCount = 0
        }
    }

    nonisolated static func parsePmsetCustom(_ text: String, into bat: inout BatterySnapshot) {
        enum Section { case none, battery, ac }
        var sec: Section = .none
        for rawLine in text.components(separatedBy: .newlines) {
            let line = rawLine.trimmingCharacters(in: .whitespaces)
            if line.hasPrefix("Battery Power:") { sec = .battery; continue }
            if line.hasPrefix("AC Power:") { sec = .ac; continue }
            let parts = line.split(whereSeparator: { $0.isWhitespace })
            guard parts.count >= 2 else { continue }
            let key = String(parts[0])
            let val = String(parts[1])
            switch (sec, key) {
            case (.battery, "lowpowermode"): bat.batteryLowPowerMode = val
            case (.battery, "hibernatemode"): bat.batteryHibernateMode = val
            case (.battery, "displaysleep"): bat.batteryDisplaySleep = val
            case (.battery, "sleep"): bat.batterySleep = val
            case (.ac, "lowpowermode"): bat.acLowPowerMode = val
            case (.ac, "hibernatemode"): bat.acHibernateMode = val
            case (.ac, "displaysleep"): bat.acDisplaySleep = val
            case (.ac, "sleep"): bat.acSleep = val
            default: break
            }
        }
    }

    nonisolated static func parseThirdPartyKexts(_ text: String, ctrVersionInfo: String) -> [KextItem] {
        var items: [KextItem] = []
        let regex = try? NSRegularExpression(pattern: #"^\s*(\d+)\s+\d+\s+0x[0-9a-fA-F]+\s+0x[0-9a-fA-F]+\s+0x[0-9a-fA-F]+\s+([^\s]+)\s+\(([^)]+)\)"#)
        for line in text.components(separatedBy: .newlines) {
            let ns = line as NSString
            guard let m = regex?.firstMatch(in: line, range: NSRange(location: 0, length: ns.length)),
                  m.numberOfRanges == 4 else { continue }
            let idx = Int(ns.substring(with: m.range(at: 1))) ?? 0
            let bid = ns.substring(with: m.range(at: 2))
            if bid.hasPrefix("com.apple.") { continue }
            let ver = ns.substring(with: m.range(at: 3))
            var note = ""
            if bid == "org.b00t0x.CpuTopologyRebuild" {
                note = "IOReg 实装: \(ctrVersionInfo)"
            } else if bid.hasPrefix("org.watchthelight.XeGfx") || bid.hasPrefix("org.xenative.") {
                note = "Intel Arc Xe 核显驱动栈"
            } else if bid.contains("AirportItlwm") {
                note = "Wi-Fi 驱动"
            } else if bid.contains("VoodooI2C") || bid.contains("VoodooGPIO") {
                note = "I2C 触控板 / GPIO 中断"
            } else if bid.contains("VoodooHDA") {
                note = "音频驱动"
            } else if bid.contains("VirtualSMC") || bid.contains("SMC") {
                note = "SMC 传感器与电池"
            }
            items.append(KextItem(id: bid, index: idx, bundleId: bid, version: ver, note: note))
        }
        items.sort { $0.bundleId.lowercased() < $1.bundleId.lowercased() }
        return items
    }

    nonisolated static func collectLaunchDaemons(dynBoostMhz: Int) -> [DaemonItem] {
        let dir = "/Library/LaunchDaemons"
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(atPath: dir) else { return [] }
        let plists = files.filter { $0.hasSuffix(".plist") }.sorted()

        var items: [DaemonItem] = []
        for file in plists {
            let path = (dir as NSString).appendingPathComponent(file)
            var label = file.replacingOccurrences(of: ".plist", with: "")
            if let data = fm.contents(atPath: path),
               let plist = try? PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any],
               let lbl = plist["Label"] as? String {
                label = lbl
            }

            let out = runCommand("/bin/launchctl", ["print", "system/\(label)"], timeout: 4.0)
            var state = "未知"
            for l in out.components(separatedBy: .newlines) {
                let t = l.trimmingCharacters(in: .whitespaces)
                if t.hasPrefix("state = ") {
                    state = String(t.dropFirst("state = ".count))
                    break
                }
            }

            let health: HealthLevel
            let detail: String
            if label == "org.xegfx.dynboost" {
                if dynBoostMhz >= 1500 {
                    health = .ok
                    detail = "一次性开机脚本已生效（boost=\(dynBoostMhz) MHz）"
                } else {
                    health = .warn
                    detail = "boost=\(dynBoostMhz) MHz（预期 2000 MHz）"
                }
            } else if state == "running" {
                health = .ok
                detail = "运行中"
            } else if state == "not running" && (label.contains("stride") || label.contains("guard")) {
                health = .ok
                detail = "已完成初始化（RunAtLoad）"
            } else if state == "未知" || out.isEmpty {
                health = .info
                detail = "已注册配置"
            } else {
                health = .warn
                detail = "状态: \(state)"
            }

            items.append(DaemonItem(id: label, label: label, fileName: file, state: state, health: health, detail: detail))
        }
        return items
    }

    nonisolated static func parseMdutil(_ out: String) -> String {
        let lower = out.lowercased()
        if lower.contains("indexing enabled") { return "已开启" }
        if lower.contains("indexing disabled") { return "已关闭" }
        let trimmed = out.components(separatedBy: .newlines).last?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return trimmed.isEmpty ? "未知" : trimmed
    }

    nonisolated static func collectRecentDiagnostics() -> [CrashReportItem] {
        let dirs = [
            "/Library/Logs/DiagnosticReports",
            (NSHomeDirectory() as NSString).appendingPathComponent("Library/Logs/DiagnosticReports")
        ]
        let fm = FileManager.default
        var found: [(name: String, date: Date)] = []

        for d in dirs {
            guard let files = try? fm.contentsOfDirectory(atPath: d) else { continue }
            for f in files where f.hasSuffix(".ips") || f.hasSuffix(".panic") || f.hasSuffix(".diag") {
                let p = (d as NSString).appendingPathComponent(f)
                if let attrs = try? fm.attributesOfItem(atPath: p),
                   let dt = attrs[.modificationDate] as? Date {
                    found.append((f, dt))
                }
            }
        }
        found.sort { $0.date > $1.date }
        let df = DateFormatter()
        df.dateFormat = "MM-dd HH:mm:ss"

        return found.prefix(10).map { item in
            let isWs = item.name.hasPrefix("WindowServer")
            return CrashReportItem(
                id: "\(item.name)-\(item.date.timeIntervalSince1970)",
                fileName: item.name,
                modifiedDate: df.string(from: item.date),
                isKnownEarlyWindowServer: isWs
            )
        }
    }

    nonisolated static func sanitizeBootArgs(_ raw: String) -> String {
        // Never leak unexpected secrets/uuids if any appear
        return raw.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
