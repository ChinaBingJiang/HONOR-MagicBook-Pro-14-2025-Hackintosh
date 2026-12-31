import SwiftUI

struct DetailRouterView: View {
    let tab: ComponentTab
    @ObservedObject var collector: SystemCollector
    @Binding var selectedTab: ComponentTab?

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                switch tab {
                case .overview:
                    OverviewView(snapshot: collector.snapshot, selectedTab: $selectedTab)
                case .cpu:
                    CpuDetailView(collector: collector)
                case .gpu:
                    GpuDetailView(gpu: collector.snapshot.gpu)
                case .memoryStorage:
                    MemoryStorageDetailView(ms: collector.snapshot.memoryStorage)
                case .battery:
                    BatteryDetailView(bat: collector.snapshot.battery)
                case .network:
                    NetworkDetailView(net: collector.snapshot.network)
                case .bluetooth:
                    BluetoothDetailView(bt: collector.snapshot.bluetooth)
                case .input:
                    InputDetailView(input: collector.snapshot.input)
                case .audio:
                    AudioDetailView(audio: collector.snapshot.audio)
                case .usbSensors:
                    UsbSensorsDetailView(us: collector.snapshot.usbSensors)
                case .system:
                    SystemDetailView(sys: collector.snapshot.system)
                }
            }
            .padding(22)
            .frame(maxWidth: 960, alignment: .leading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}

// MARK: - 1. Overview

private struct OverviewView: View {
    let snapshot: SystemSnapshot
    @Binding var selectedTab: ComponentTab?

    private let kpiCols = [
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12),
        GridItem(.flexible(), spacing: 12)
    ]

    private let moduleCols = [
        GridItem(.adaptive(minimum: 190), spacing: 10)
    ]

    var body: some View {
        PageHeader(
            tab: .overview,
            subtitle: "HONOR MagicBook Pro 14 2025 · macOS \(snapshot.system.macOSVersion) (\(snapshot.system.macOSBuild))",
            health: snapshot.overallHealth
        )

        // Health score hero banner
        SettingsCard {
            HStack(spacing: 18) {
                ZStack {
                    Circle()
                        .stroke(snapshot.overallHealth.color.opacity(0.18), lineWidth: 8)
                    Circle()
                        .trim(from: 0, to: CGFloat(snapshot.healthScore) / 100.0)
                        .stroke(snapshot.overallHealth.color, style: StrokeStyle(lineWidth: 8, lineCap: .round))
                        .rotationEffect(.degrees(-90))
                    VStack(spacing: 0) {
                        Text("\(snapshot.healthScore)")
                            .font(.title.weight(.bold))
                            .monospacedDigit()
                        Text("健康分")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                .frame(width: 68, height: 68)

                VStack(alignment: .leading, spacing: 4) {
                    Text(snapshot.overallHealth == .ok ? "所有核心适配组件运行良好" : "部分组件有可优化项或状态提示")
                        .font(.headline)
                    Text("SMBIOS \(snapshot.system.smbiosModel) · Darwin \(snapshot.system.darwinRelease) · 已运行 \(Formatters.uptime(snapshot.system.uptimeSeconds))")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 12) {
                        if let t = snapshot.cpu.pkgTempC {
                            Label(String(format: "封装 %.1f °C", t), systemImage: "thermometer.medium")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        if let w = snapshot.cpu.pkgPowerW {
                            Label(String(format: "功耗 %.2f W", w), systemImage: "bolt.fill")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                        Label("CTR \(snapshot.cpu.a2HwpPatched ? "HWP 已解锁" : "未解锁")", systemImage: "cpu")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
            }
        }

        // 4 KPI rings
        LazyVGrid(columns: kpiCols, spacing: 12) {
            MetricRingCard(
                title: "处理器",
                valueText: String(format: "%.1f%%", snapshot.cpu.totalUsagePercent),
                subText: snapshot.cpu.pkgTempC.map { String(format: "%.1f °C · %.2f W", $0, snapshot.cpu.pkgPowerW ?? 0) } ?? "16 核混合调度",
                progress: snapshot.cpu.totalUsagePercent / 100.0,
                color: .indigo
            )
            MetricRingCard(
                title: "内存",
                valueText: Formatters.bytes(snapshot.memoryStorage.usedBytes),
                subText: "共 \(Formatters.bytes(snapshot.memoryStorage.totalBytes))",
                progress: snapshot.memoryStorage.usedRatio,
                color: .teal
            )
            MetricRingCard(
                title: "Arc 130T",
                valueText: "\(snapshot.gpu.gtActMhz) MHz",
                subText: "Stage \(snapshot.gpu.stage) · Metal \(Formatters.bytes(snapshot.gpu.metalRecommendedBytes))",
                progress: Double(snapshot.gpu.gtActMhz) / Double(max(snapshot.gpu.gtMaxMhz, 2250)),
                color: .purple
            )
            MetricRingCard(
                title: "电池",
                valueText: "\(snapshot.battery.percent)%",
                subText: "\(snapshot.battery.stateLabel) · 健康 \(String(format: "%.1f%%", snapshot.battery.healthPercent))",
                progress: Double(snapshot.battery.percent) / 100.0,
                color: .green
            )
        }

        // Component quick grid
        SettingsCard("适配组件状态速览") {
            LazyVGrid(columns: moduleCols, spacing: 10) {
                ForEach(ComponentTab.allCases.filter { $0 != .overview }) { tab in
                    Button {
                        selectedTab = tab
                    } label: {
                        HStack(spacing: 10) {
                            SidebarIcon(symbol: tab.sfSymbol, color: tab.iconColor)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(tab.title)
                                    .font(.subheadline.weight(.medium))
                                    .foregroundStyle(.primary)
                                Text(summaryText(for: tab))
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                            }
                            Spacer()
                            StatusDot(level: snapshot.health(for: tab), size: 7)
                        }
                        .padding(10)
                        .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                    .buttonStyle(.plain)
                }
            }
        }

        // System summary
        SettingsCard("平台摘要") {
            KeyValueRow(label: "处理器", value: "\(snapshot.cpu.brandString) (4P + 8E + 2LPE)")
            KeyValueRow(label: "核显与屏幕", value: "Arc 130T (8086:7D51) · \(snapshot.gpu.displayName) \(snapshot.gpu.uiLooksLike)")
            KeyValueRow(label: "存储设备", value: "\(snapshot.memoryStorage.nvmeModel) · \(snapshot.memoryStorage.nvmeSize) (\(snapshot.memoryStorage.nvmeLinkSpeed) \(snapshot.memoryStorage.nvmeLinkWidth))")
            KeyValueRow(label: "第三方内核扩展", value: "已加载 \(snapshot.system.kexts.count) 个", showDivider: false)
        }
    }

    private func summaryText(for tab: ComponentTab) -> String {
        switch tab {
        case .overview: return ""
        case .cpu: return snapshot.cpu.a2HwpPatched ? "HWP 已解锁 · \(snapshot.cpu.ctrVersionInfo)" : "等待检查"
        case .gpu: return "Stage \(snapshot.gpu.stage) · \(snapshot.gpu.gtActMhz) MHz"
        case .memoryStorage: return "\(Formatters.bytes(snapshot.memoryStorage.usedBytes)) / \(Formatters.bytes(snapshot.memoryStorage.totalBytes))"
        case .battery: return "\(snapshot.battery.percent)% · 循环 \(snapshot.battery.cycleCount)"
        case .network: return snapshot.network.isOn2Ghz ? "2.4 GHz · 建议切 5 GHz" : snapshot.network.wifiStatus
        case .bluetooth: return snapshot.bluetooth.powerOn ? "已开启 · \(snapshot.bluetooth.devices.filter { $0.connected }.count) 个已连" : "已关闭"
        case .input: return snapshot.input.trackpadPresent ? "I2C 中断模式正常" : "未检测到"
        case .audio: return snapshot.audio.defaultOutputName
        case .usbSensors: return snapshot.usbSensors.smcAvailable ? "SMC \(snapshot.usbSensors.smcTotalKeys) 键" : "SMC 不可用"
        case .system: return "\(snapshot.system.kexts.count) Kexts · \(snapshot.system.daemons.count) Daemons"
        }
    }
}

// MARK: - 2. CPU & HWP

private struct CpuDetailView: View {
    @ObservedObject var collector: SystemCollector
    @State private var showHwpTable = true

    private var cpu: CpuSnapshot { collector.snapshot.cpu }

    private let coreCols = [
        GridItem(.adaptive(minimum: 105), spacing: 8)
    ]

    var body: some View {
        PageHeader(
            tab: .cpu,
            subtitle: "\(cpu.brandString) · 4P + 8E + 2LPE 无超线程",
            health: cpu.health
        )

        // Real-time overview & power
        SettingsCard("实时状态与功耗") {
            KeyValueRow(label: "总占用率", value: String(format: "%.1f%%", cpu.totalUsagePercent))
            KeyValueRow(label: "系统平均负载 (1/5/15m)", value: String(format: "%.2f / %.2f / %.2f", cpu.loadAvg1, cpu.loadAvg5, cpu.loadAvg15))
            KeyValueRow(label: "CPU 封装温度 (SMC TC0P)", value: cpu.pkgTempC.map { String(format: "%.1f °C", $0) } ?? "未读取")
            KeyValueRow(
                label: "CPU 封装功耗 (SMC PCPR)",
                value: cpu.pkgPowerW.map { String(format: "%.2f W (IA %.2f W · GT %.2f W)", $0, cpu.iaPowerW ?? 0, cpu.gtPowerW ?? 0) } ?? "未读取",
                showDivider: false
            )
        }

        // 14-core live grid grouped by P / E / LPE
        SettingsCard("16 核实时负载分布") {
            VStack(alignment: .leading, spacing: 12) {
                coreGroupSection(title: "性能核 (P-Cores · Lion Cove)", items: cpu.cores.filter { $0.kind == .pCore })
                coreGroupSection(title: "能效核 (E-Cores · Skymont)", items: cpu.cores.filter { $0.kind == .eCore })
                coreGroupSection(title: "低功耗岛核 (LPE-Cores)", items: cpu.cores.filter { $0.kind == .lpeCore })
            }
        }

        // Built-in 1T/14T real clock benchmark
        SettingsCard("1T / 14T 实时测频验证（4× addq 串行延迟链）") {
            Button {
                collector.runBenchmark()
            } label: {
                if collector.isRunningBenchmark {
                    HStack(spacing: 6) {
                        ProgressView().controlSize(.small)
                        Text("测频中...")
                    }
                } else {
                    Label("立即测频", systemImage: "speedometer")
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(collector.isRunningBenchmark)
        } content: {
            if let b = collector.benchResult {
                KeyValueRow(label: "单核 (1T) 最佳实测主频", value: String(format: "%.2f GHz (%.1f ms)", b.singleBestGhz, b.singleBestMs), badge: b.singleBestGhz >= 4.2 ? .ok : .warn)
                KeyValueRow(label: "单核 (1T) 平均主频 / P 核命中", value: String(format: "%.2f GHz · %d / %d 次命中 P 核", b.singleAvgGhz, b.singlePHits, b.singleTrialsCount), badge: b.singlePHits == b.singleTrialsCount ? .ok : .warn)
                KeyValueRow(label: "\(b.multiThreadCount) 线程并发墙钟耗时", value: String(format: "%.1f ms", b.multiWallMs))
                KeyValueRow(label: "\(b.multiThreadCount) 线程各核频率范围", value: String(format: "最低 %.2f / 均值 %.2f / 最高 %.2f GHz", b.multiMinGhz, b.multiAvgGhz, b.multiMaxGhz), showDivider: !b.singleTrialsSummary.isEmpty)
                if !b.singleTrialsSummary.isEmpty {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(b.singleTrialsSummary, id: \.self) { line in
                            Text(line)
                                .font(.caption.monospacedDigit())
                                .foregroundStyle(.secondary)
                        }
                    }
                    .padding(.top, 8)
                }
            } else {
                Text("点击右上角“立即测频”，将使用纯汇编串行依赖链快速测量单核真实睿频（验证 P 核调度与 4.8+ GHz 加速）与 14 线程全核吞吐（约耗时 0.8 秒，无需管理员权限）。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
        }

        // CpuTopologyRebuild & HWP status
        SettingsCard("CpuTopologyRebuild 混合核调度与 HWP") {
            KeyValueRow(label: "版本标识", value: cpu.ctrVersionInfo, badge: cpu.ctrPresent ? .ok : .error)
            KeyValueRow(label: "HWP 满血解锁 (A2HwpPatched)", value: cpu.a2HwpPatched ? "已生效 (desired=0, max=255)" : "未生效", badge: cpu.a2HwpPatched ? .ok : .warn)
            KeyValueRow(label: "拓扑不变量校验 (inv=OK)", value: cpu.a2InvariantsOK ? "通过 (unifypset)" : "需检查", badge: cpu.a2InvariantsOK ? .ok : .warn)
            KeyValueRow(label: "固件功耗墙 (MSR 0x610)", value: cpu.pl1Watts != nil ? String(format: "PL1 %.1f W · PL2 %.1f W · Lock=%@", cpu.pl1Watts!, cpu.pl2Watts ?? 0, (cpu.plLocked ?? false) ? "1" : "0") : "未读取")
            KeyValueRow(label: "睿频倍频表 (MSR 0x1AD)", value: cpu.turboRatios.isEmpty ? "未读取" : cpu.turboRatios.map(String.init).joined(separator: " / "))
            KeyValueRow(label: "硬件 HWP / EPB (0x770 / 0x1B0)", value: "\(cpu.hwpEnabled ? "已开启" : "未开启") · EPB=\(cpu.epbValue.map(String.init) ?? "-")", showDivider: false)
        }

        // 16-core A2HwpDump table
        if !cpu.hwpRows.isEmpty {
            SettingsCard("16 核 MSR (0x771 / 0x774) 解码表") {
                Button(showHwpTable ? "收起" : "展开") {
                    showHwpTable.toggle()
                }
                .buttonStyle(.link)
            } content: {
                if showHwpTable {
                    VStack(spacing: 4) {
                        HStack {
                            Text("核").frame(width: 56, alignment: .leading)
                            Text("APIC").frame(width: 44, alignment: .trailing)
                            Text("0x771 Hi/Guar/Eff").frame(maxWidth: .infinity, alignment: .trailing)
                            Text("0x774 Min/Max/Des").frame(maxWidth: .infinity, alignment: .trailing)
                            Text("EPP").frame(width: 48, alignment: .trailing)
                        }
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.bottom, 4)

                        Divider()

                        ForEach(cpu.hwpRows) { row in
                            HStack {
                                HStack(spacing: 5) {
                                    Circle().fill(row.kind.color).frame(width: 6, height: 6)
                                    Text("\(row.label) (c\(row.id))")
                                }
                                .frame(width: 82, alignment: .leading)
                                Text("a\(row.apicId)")
                                    .frame(width: 40, alignment: .trailing)
                                Text("\(row.capHi) / \(row.capGuar) / \(row.capEff)")
                                    .frame(maxWidth: .infinity, alignment: .trailing)
                                Text("\(row.reqMin) / \(row.reqMax) / \(row.reqDes)")
                                    .foregroundStyle(row.reqMax == 255 && row.reqDes == 0 ? .green : .orange)
                                    .frame(maxWidth: .infinity, alignment: .trailing)
                                Text(String(format: "0x%02X", row.reqEpp))
                                    .frame(width: 48, alignment: .trailing)
                            }
                            .font(.caption.monospacedDigit())
                            .padding(.vertical, 2)
                        }
                    }
                } else {
                    Text("已解码 \(cpu.hwpRows.count) 颗核心的 HWP 能力与请求寄存器。")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    @ViewBuilder
    private func coreGroupSection(title: String, items: [CoreUsageItem]) -> some View {
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: 6) {
                Text(title)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                LazyVGrid(columns: coreCols, spacing: 8) {
                    ForEach(items) { item in
                        CoreBarTile(item: item)
                    }
                }
            }
        }
    }
}

// MARK: - 3. GPU & Display

private struct GpuDetailView: View {
    let gpu: GpuSnapshot

    var body: some View {
        PageHeader(
            tab: .gpu,
            subtitle: "Intel Arc 130T (\(gpu.pciVendorId):\(gpu.pciDeviceId)) · \(gpu.displayName) OLED 120 Hz",
            health: gpu.health
        )

        SettingsCard("GT 频率与加速状态") {
            ClockRangeBar(
                actMhz: gpu.gtActMhz,
                reqMhz: gpu.gtReqMhz,
                minMhz: gpu.gtMinMhz,
                boostMhz: gpu.dynBoostMhz > 0 ? gpu.dynBoostMhz : gpu.gtBoostMhz,
                maxMhz: gpu.gtMaxMhz
            )
            Divider().padding(.vertical, 8)
            KeyValueRow(label: "XeGfx 启动阶段 (debug.xegfx_stage)", value: "Stage \(gpu.stage)", badge: gpu.stage == 7 ? .ok : .error)
            KeyValueRow(label: "动态提频目标 (dynboost)", value: "\(gpu.dynBoostMhz) MHz", badge: gpu.dynBoostMhz >= 1500 ? .ok : .warn)
            KeyValueRow(label: "AGDC / K5 链路", value: "\(gpu.agdcActive ? "已启用" : "未启用") · K5=\(gpu.agdcK5 ? "是" : "否")")
            KeyValueRow(label: "累计 Flip / VBlank", value: "\(gpu.flipsCount) flips · \(gpu.vblankCount) vblanks", showDivider: false)
        }

        SettingsCard("显存三视角对比（实际 Metal vs 外观修正 vs 帧缓冲）") {
            KeyValueRow(label: "Metal 实际统一显存 (推荐工作集)", value: Formatters.bytes(gpu.metalRecommendedBytes), badge: gpu.metalRecommendedBytes > 4_000_000_000 ? .ok : .warn)
            KeyValueRow(label: "Metal 设备名", value: gpu.metalName)
            KeyValueRow(label: "NMXAccel GART / 扫描面缓冲", value: "\(Formatters.bytes(gpu.gartSizeBytes)) · 扫描面 \(Formatters.bytes(gpu.inUseVidBytes))（不含 XeMTL/DRM 显存）")
            KeyValueRow(
                label: "OpenCore 外观注入 (VRAM,totalMB)",
                value: gpu.devicePropVramMB.map { "\($0) MB (\($0 / 1024) GB)" } ?? "未在当前启动生效（重启后生效）",
                badge: gpu.devicePropVramMB != nil ? .ok : .info
            )
            KeyValueRow(label: "系统信息当前显示 (SPDisplays)", value: "\(gpu.spModelName) · \(gpu.spVramDisplay)")
            KeyValueRow(label: "IOFBMemorySize (KMS 扫描缓冲)", value: Formatters.bytes(gpu.iofbMemoryBytes), showDivider: false)
        }

        TipBanner(
            level: .info,
            title: "为什么 NMXAccel 扫描面缓冲固定约 99.5 MB？",
            message: "该值（inUseVidMemoryBytes）仅统计 WindowServer 交给显示管道的 4 块 3120×2080 扫描输出帧缓冲（4 × 24.88 MB）；所有 Metal / Vulkan 纹理与计算显存均由 XeMTLDriver 直接经 DRM/GEM 从 32 GB 统一内存分配，不经过 NMXAccel 记账，这与活动监视器不统计 XeMTL GPU 占用的原因相同。"
        )

        if gpu.devicePropVramMB == nil {
            TipBanner(
                level: .info,
                title: "外观显存修正将在下次重启后生效",
                message: "OpenCore DeviceProperties 仅在开机引导阶段注入 GFX0@2；Metal 统一显存 (\(Formatters.bytes(gpu.metalRecommendedBytes))) 已处于全容量可用状态，重启后“关于本机”与“系统信息”将更新为 Intel Arc 130T Graphics 16384 MB。"
            )
        }

        SettingsCard("面板与着色器缓存 (spvcache)") {
            KeyValueRow(label: "内屏面板", value: "\(gpu.displayName) · \(gpu.resolution)")
            KeyValueRow(label: "HiDPI 逻辑分辨率", value: gpu.uiLooksLike)
            KeyValueRow(label: "Framebuffer 驱动 / Pitch", value: "\(gpu.fbVersion.isEmpty ? "XeGfxDisplay" : gpu.fbVersion) · rowBytes=\(gpu.scanoutPitch)", badge: gpu.fbReady ? .ok : .error)
            KeyValueRow(label: "共享着色器缓存 (spvcache)", value: "\(gpu.spvFileCount) 个 .spv · \(Formatters.bytes(gpu.spvTotalBytes)) · 权限 \(gpu.spvPermOctal)", badge: gpu.spvPermOctal == "1777" ? .ok : .warn)
            KeyValueRow(label: "xemtl 实时缓存未命中", value: "\(gpu.xemtlMissCount ?? 0) 次", badge: (gpu.xemtlMissCount ?? 0) == 0 ? .ok : .warn, showDivider: false)
        }

        SettingsCard("渲染队列与驱动统计") {
            KeyValueRow(label: "ExecBuf 提交", value: gpu.ebSummary.isEmpty ? "-" : gpu.ebSummary)
            KeyValueRow(label: "Page-Off 统计", value: gpu.pageOffSummary.isEmpty ? "-" : gpu.pageOffSummary)
            KeyValueRow(label: "Surface / Texture / Recovery", value: "\(gpu.surfaceCount) surfaces · \(gpu.textureCount) textures · \(gpu.recoveryCount) recoveries")
            if !gpu.rqSummary.isEmpty {
                VStack(alignment: .leading, spacing: 3) {
                    Text("请求队列延迟 (debug.xegfx_rq)")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                    Text(gpu.rqSummary)
                        .font(.caption.monospaced())
                        .foregroundStyle(.secondary)
                        .textSelection(.enabled)
                }
                .padding(.top, 8)
            }
        }

        TipBanner(
            level: .info,
            title: "为什么系统“活动监视器”里 GPU 占用一直显示 0%？",
            message: "XeMTLDriver 通过自定义 DRM 用户态通道直接向核显提交命令，绕过了苹果原生的 IOAccelCommandQueue 计数器，因此活动监视器无法统计其占用；核显实际已全程加速工作，可通过上方 GT 频率、ExecBuf 与 Flip 计数观察实时负载。"
        )
    }
}

// MARK: - 4. Memory & Storage

private struct MemoryStorageDetailView: View {
    let ms: MemoryStorageSnapshot

    var body: some View {
        PageHeader(
            tab: .memoryStorage,
            subtitle: "\(Formatters.bytes(ms.totalBytes)) 统一内存 · \(ms.nvmeModel)",
            health: ms.health
        )

        SettingsCard("内存占用分布") {
            SegmentedBar(
                items: [
                    SegmentedBarItem(label: "活跃", value: Double(ms.activeBytes), color: .teal, detail: Formatters.bytes(ms.activeBytes)),
                    SegmentedBarItem(label: "联动", value: Double(ms.wiredBytes), color: .orange, detail: Formatters.bytes(ms.wiredBytes)),
                    SegmentedBarItem(label: "压缩", value: Double(ms.compressedBytes), color: .purple, detail: Formatters.bytes(ms.compressedBytes)),
                    SegmentedBarItem(label: "缓存", value: Double(ms.cachedBytes), color: .blue, detail: Formatters.bytes(ms.cachedBytes)),
                    SegmentedBarItem(label: "空闲", value: Double(ms.freeBytes), color: .gray.opacity(0.4), detail: Formatters.bytes(ms.freeBytes))
                ],
                total: Double(max(ms.totalBytes, 1))
            )
            Divider().padding(.vertical, 8)
            KeyValueRow(label: "物理总内存", value: Formatters.bytes(ms.totalBytes))
            KeyValueRow(label: "已使用（活跃 + 联动 + 压缩）", value: "\(Formatters.bytes(ms.usedBytes)) (\(String(format: "%.1f%%", ms.usedRatio * 100)))")
            KeyValueRow(label: "交换空间 (Swap)", value: "\(Formatters.bytes(ms.swapUsedBytes)) / \(Formatters.bytes(ms.swapTotalBytes))", showDivider: false)
        }

        SettingsCard("NVMe 固态硬盘与 APFS 卷") {
            KeyValueRow(label: "硬盘型号", value: "\(ms.nvmeModel) (\(ms.nvmeSize))")
            KeyValueRow(label: "PCIe 链路", value: "\(ms.nvmeLinkSpeed) \(ms.nvmeLinkWidth)", badge: ms.nvmeLinkSpeed.contains("16.0") ? .ok : .info)
            KeyValueRow(label: "S.M.A.R.T. 状态", value: ms.nvmeSmartStatus.isEmpty ? "未知" : ms.nvmeSmartStatus, badge: ms.nvmeSmartStatus == "Verified" ? .ok : .warn)
            KeyValueRow(label: "TRIM 支持 / 固件版本", value: "\(ms.nvmeTrimSupport) · \(ms.nvmeRevision)")
            KeyValueRow(label: "系统卷可用空间", value: "\(Formatters.bytes(ms.rootAvailableBytes)) / \(Formatters.bytes(ms.rootTotalBytes))")
            KeyValueRow(label: "休眠镜像 (/var/vm/sleepimage)", value: ms.sleepImageExists ? Formatters.bytes(ms.sleepImageBytes) : "已清理 (hibernatemode=0)", badge: ms.sleepImageExists ? .info : .ok)
            KeyValueRow(label: "FileVault 加密", value: ms.fileVaultStatus, showDivider: false)
        }
    }
}

// MARK: - 5. Battery & Power

private struct BatteryDetailView: View {
    let bat: BatterySnapshot

    var body: some View {
        PageHeader(
            tab: .battery,
            subtitle: "\(bat.stateLabel) · 当前电量 \(bat.percent)%",
            health: bat.health
        )

        SettingsCard("电池健康与实时电源") {
            HStack(alignment: .firstTextBaseline) {
                Text("\(bat.percent)%")
                    .font(.system(size: 32, weight: .bold))
                    .monospacedDigit()
                Text(bat.stateLabel)
                    .font(.headline)
                    .foregroundStyle(.secondary)
                Spacer()
                if bat.externalConnected && bat.adapterWatts > 0 {
                    StatusBadge(level: .ok, text: "电源适配器 \(bat.adapterWatts) W")
                }
            }
            .padding(.bottom, 6)

            ProgressView(value: Double(bat.percent), total: 100.0)
                .tint(bat.percent > 20 ? .green : .orange)
                .padding(.bottom, 10)

            KeyValueRow(label: "电池健康度 (最大/设计容量)", value: String(format: "%.1f%% (%d / %d mAh)", bat.healthPercent, bat.maxCapacityMah, bat.designCapacityMah), badge: bat.healthPercent >= 80 ? .ok : .warn)
            KeyValueRow(label: "循环次数", value: "\(bat.cycleCount) 次")
            KeyValueRow(label: "实时电压 / 电流 / 功率", value: String(format: "%.2f V · %lld mA · %.2f W", Double(bat.voltageMv) / 1000.0, bat.instantAmperageMa, bat.liveWatts))
            KeyValueRow(
                label: "电池温度",
                value: String(format: "%.1f °C%@", bat.tempC, bat.tempIsFallbackEstimate ? "（SMC TB0T 未暴露，为系统默认估值）" : ""),
                showDivider: false
            )
        }

        SettingsCard("电源管理策略 (pmset)") {
            KeyValueRow(label: "电池模式 lowpowermode", value: bat.batteryLowPowerMode == "0" ? "0（已关闭，满血性能）" : bat.batteryLowPowerMode, badge: bat.batteryLowPowerMode == "0" ? .ok : .warn)
            KeyValueRow(label: "电池模式 hibernatemode / displaysleep / sleep", value: "\(bat.batteryHibernateMode) / \(bat.batteryDisplaySleep)m / \(bat.batterySleep)m")
            KeyValueRow(label: "外接电源 lowpowermode", value: bat.acLowPowerMode)
            KeyValueRow(label: "外接电源 hibernatemode / displaysleep / sleep", value: "\(bat.acHibernateMode) / \(bat.acDisplaySleep)m / \(bat.acSleep)m")
            KeyValueRow(label: "温控限制 (pmset -g therm)", value: bat.thermSummary.isEmpty ? "无降频" : bat.thermSummary, showDivider: false)
        }
    }
}

// MARK: - 6. Network & Wi-Fi

private struct NetworkDetailView: View {
    let net: NetworkSnapshot

    var body: some View {
        PageHeader(
            tab: .network,
            subtitle: "Intel Wi-Fi 6E AX211 (AirportItlwm) · NullEthernet (en0)",
            health: net.health
        )

        if net.isOn2Ghz {
            TipBanner(
                level: .warn,
                title: "当前 Wi-Fi 连接在 2.4 GHz 频段",
                message: "当前信道为 \(net.wifiChannel)（速率上限 \(net.wifiTxRate)）。该网卡支持完整 5 GHz 802.11ac，建议在路由器或系统 Wi-Fi 中优先连接 5 GHz 频段以获得更低延迟和更高吞吐。"
            )
        }

        SettingsCard("无线网卡 (\(net.wifiInterface))") {
            KeyValueRow(label: "驱动与设备", value: "\(net.wifiDriver) · \(net.wifiCardType)")
            KeyValueRow(label: "连接状态", value: net.wifiStatus, badge: net.wifiStatus.contains("已连接") ? .ok : .warn)
            KeyValueRow(label: "PHY 模式 / 信道", value: "\(net.wifiPhyMode) · \(net.wifiChannel)", badge: net.isOn2Ghz ? .warn : .ok)
            KeyValueRow(label: "协商速率 (TxRate)", value: net.wifiTxRate)
            KeyValueRow(label: "国家码 / 局域网 IPv4", value: "\(net.wifiCountryCode) · \(net.wifiIpv4)", showDivider: false)
        }

        SettingsCard("虚拟内置以太网 (\(net.ethInterface))") {
            KeyValueRow(label: "驱动", value: "NullEthernet (用于 Apple ID / iServices en0 校验)")
            KeyValueRow(label: "接口状态", value: net.ethPresent ? (net.ethUp ? "存在且已启用" : "已注册") : "未检测到", badge: net.ethPresent ? .ok : .warn, showDivider: false)
        }
    }
}

// MARK: - 7. Bluetooth

private struct BluetoothDetailView: View {
    let bt: BluetoothSnapshot

    var body: some View {
        PageHeader(
            tab: .bluetooth,
            subtitle: "Intel AX211 Bluetooth (8087:0033) · IntelBluetoothFirmware 2.5.3",
            health: bt.health
        )

        SettingsCard("控制器状态") {
            KeyValueRow(label: "蓝牙电源", value: bt.powerOn ? "已开启" : "已关闭", badge: bt.powerOn ? .ok : .warn)
            KeyValueRow(label: "总线传输 / 芯片标识", value: "\(bt.transport) · \(bt.chipset)")
            KeyValueRow(label: "固件版本", value: bt.firmwareVersion)
            KeyValueRow(label: "支持协议", value: bt.supportedServices, showDivider: false)
        }

        SettingsCard("已配对与已连接设备（已隐藏 MAC 地址）") {
            if bt.devices.isEmpty {
                Text("当前无已配对或已连接的蓝牙设备。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(Array(bt.devices.enumerated()), id: \.element.id) { idx, dev in
                    KeyValueRow(
                        label: "\(dev.name) (\(dev.minorType))",
                        value: "\(dev.connected ? "已连接" : "未连接") · \(dev.vendorId):\(dev.productId)",
                        badge: dev.connected ? .ok : .info,
                        showDivider: idx < bt.devices.count - 1
                    )
                }
            }
        }
    }
}

// MARK: - 8. Trackpad & Input

private struct InputDetailView: View {
    let input: InputSnapshot

    var body: some View {
        PageHeader(
            tab: .input,
            subtitle: "I2C1 触控板 (VoodooI2C + VoodooGPIOMeteorLakeP) · PS2 键盘",
            health: input.health
        )

        SettingsCard("I2C 触控板") {
            KeyValueRow(label: "HID 设备状态", value: input.trackpadPresent ? "已挂载 (VoodooI2CHIDDevice)" : "未检测到", badge: input.trackpadPresent ? .ok : .error)
            KeyValueRow(label: "VendorID : ProductID", value: "\(input.vendorIdHex) : \(input.productIdHex)")
            KeyValueRow(label: "EventSystem 接管", value: input.openedByEventSystem ? "是（多点触控手势已启用）" : "否", badge: input.openedByEventSystem ? .ok : .warn, showDivider: false)
        }

        SettingsCard("GPIO 中断控制器与键盘") {
            KeyValueRow(label: "GPIO 驱动类", value: input.gpioClass)
            KeyValueRow(label: "ACPI 匹配节点", value: input.gpioMatched, badge: input.gpioMatched == "INTC105E" ? .ok : .warn)
            KeyValueRow(label: "引脚中断诊断 (RegisteredPinDiag)", value: input.gpioPinDiag)
            KeyValueRow(label: "启动预初始化 (BootPreInitIEIS)", value: input.gpioBootPreInit)
            KeyValueRow(label: "PS2 内置键盘驱动", value: input.ps2KeyboardLoaded ? "VoodooPS2Keyboard 已加载" : "未加载", badge: input.ps2KeyboardLoaded ? .ok : .warn, showDivider: false)
        }
    }
}

// MARK: - 9. Audio

private struct AudioDetailView: View {
    let audio: AudioSnapshot

    var body: some View {
        PageHeader(
            tab: .audio,
            subtitle: "ALC256 · VoodooHDA 3.7.0 (layout-id=\(audio.layoutId))",
            health: audio.health
        )

        SettingsCard("音频路由摘要") {
            KeyValueRow(label: "默认输出设备", value: audio.defaultOutputName, badge: audio.defaultOutputName != "无" ? .ok : .warn)
            KeyValueRow(label: "默认输入设备", value: audio.defaultInputName)
            KeyValueRow(label: "驱动配置", value: "\(audio.driverName) · voodoo-layout-id=\(audio.layoutId)", showDivider: false)
        }

        SettingsCard("已注册音频设备") {
            if audio.devices.isEmpty {
                Text("未检测到音频设备。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(Array(audio.devices.enumerated()), id: \.element.id) { idx, dev in
                    let ch = dev.outputChannels > 0 ? "输出 \(dev.outputChannels)ch" : "输入 \(dev.inputChannels)ch"
                    let defTag = dev.isDefaultOutput ? " · 默认输出" : (dev.isDefaultInput ? " · 默认输入" : "")
                    KeyValueRow(
                        label: dev.name,
                        value: "\(dev.manufacturer) · \(dev.transport) · \(ch)\(defTag)",
                        badge: (dev.isDefaultOutput || dev.isDefaultInput) ? .ok : .info,
                        showDivider: idx < audio.devices.count - 1
                    )
                }
            }
        }
    }
}

// MARK: - 10. USB & Sensors

private struct UsbSensorsDetailView: View {
    let us: UsbSensorsSnapshot

    private let tempCols = [
        GridItem(.adaptive(minimum: 90), spacing: 8)
    ]

    var body: some View {
        PageHeader(
            tab: .usbSensors,
            subtitle: "VirtualSMC 1.3.9 非 root 传感器 · USB 3.2 总线与外设",
            health: us.health
        )

        SettingsCard("AppleSMC 温度、功耗与传感器") {
            KeyValueRow(label: "AppleSMC 服务", value: us.smcAvailable ? "可用（共 \(us.smcTotalKeys) 个键）" : "不可用", badge: us.smcAvailable ? .ok : .warn)
            KeyValueRow(label: "CPU 封装温度 (TC0P/TC0D)", value: us.cpuPkgTempC.map { String(format: "%.1f °C", $0) } ?? "未读取")
            KeyValueRow(label: "CPU 封装功耗 (PCPR)", value: us.pkgPowerW.map { String(format: "%.2f W", $0) } ?? "未读取")
            KeyValueRow(label: "IA 核心 / GT 核显功耗", value: String(format: "IA %.2f W · GT %.2f W", us.iaPowerW ?? 0, us.gtPowerW ?? 0))
            KeyValueRow(
                label: "风扇传感器 (FNum)",
                value: us.fanCount > 0
                    ? "检测到 \(us.fanCount) 个风扇（F0: \(us.fan0Rpm.map { String(format: "%.0f RPM", $0) } ?? "-")）"
                    : "EC 未暴露风扇键 (FNum=0，由主板 EC 自主温控)",
                badge: us.fanCount > 0 ? .ok : .info
            )
            KeyValueRow(
                label: "环境光传感器 (ALV0 / AppleLMUController)",
                value: us.ambientLightAvailable ? "正常 (valid=\(us.ambientValid ? 1 : 0), chan0=\(us.ambientChan0) 原始值)" : (us.lmuControllerActive ? "驱动已加载" : "未检测到"),
                badge: us.ambientLightAvailable ? .ok : .info
            )
            KeyValueRow(
                label: "合盖传感器 (MSLD)",
                value: us.lidAvailable ? (us.lidClosed ? "合盖" : "展开") : "未读取",
                showDivider: !us.coreTemps.isEmpty
            )

            if !us.coreTemps.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("SMC 逐核温度")
                        .font(.caption.weight(.semibold))
                        .foregroundStyle(.secondary)
                        .padding(.top, 8)
                    LazyVGrid(columns: tempCols, spacing: 8) {
                        ForEach(us.coreTemps) { ct in
                            VStack(spacing: 2) {
                                Text(ct.id)
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                                Text(String(format: "%.0f °C", ct.celsius))
                                    .font(.subheadline.weight(.semibold))
                                    .monospacedDigit()
                                    .foregroundStyle(ct.celsius >= 85 ? .orange : .primary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 6)
                            .background(Color.primary.opacity(0.03), in: RoundedRectangle(cornerRadius: 7, style: .continuous))
                        }
                    }
                }
            }
        }

        SettingsCard("USB 控制器与已连接外设（已隐藏序列号）") {
            ForEach(Array(us.usbControllers.enumerated()), id: \.offset) { idx, ctrl in
                KeyValueRow(label: "控制器 \(idx + 1)", value: ctrl, showDivider: idx < us.usbControllers.count - 1 || !us.usbDevices.isEmpty)
            }
            ForEach(Array(us.usbDevices.enumerated()), id: \.element.id) { idx, dev in
                KeyValueRow(
                    label: dev.name,
                    value: "\(dev.vendorName) (\(dev.vendorId):\(dev.productId)) · \(dev.speed)",
                    showDivider: idx < us.usbDevices.count - 1
                )
            }
        }

        SettingsCard("特殊硬件适配说明") {
            KeyValueRow(label: "磁吸摄像头", value: us.cameraNames.isEmpty ? "当前未插入或未识别" : us.cameraNames.joined(separator: ", "), badge: us.cameraNames.isEmpty ? .info : .ok)
            KeyValueRow(label: "电源键指纹 (Egistec 1c7a:05aa)", value: "macOS 无第三方指纹驱动支持", badge: .unsupported)
            KeyValueRow(label: "雷电 / USB4 控制器", value: "Arrow Lake-H 雷电暂未适配", badge: .unsupported, showDivider: false)
        }
    }
}

// MARK: - 11. System, Kexts & Daemons

private struct SystemDetailView: View {
    let sys: SystemInfoSnapshot
    @State private var kextQuery = ""

    private var filteredKexts: [KextItem] {
        let q = kextQuery.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if q.isEmpty { return sys.kexts }
        return sys.kexts.filter {
            $0.bundleId.lowercased().contains(q) || $0.note.lowercased().contains(q)
        }
    }

    var body: some View {
        PageHeader(
            tab: .system,
            subtitle: "macOS \(sys.macOSVersion) (\(sys.macOSBuild)) · Darwin \(sys.darwinRelease) · \(sys.smbiosModel)",
            health: sys.health
        )

        SettingsCard("引导与系统环境（已脱敏）") {
            KeyValueRow(label: "macOS 版本 / Build", value: "\(sys.macOSVersion) (\(sys.macOSBuild))")
            KeyValueRow(label: "Darwin 内核", value: sys.darwinRelease)
            KeyValueRow(label: "SMBIOS 机型", value: sys.smbiosModel)
            KeyValueRow(label: "连续运行时长", value: Formatters.uptime(sys.uptimeSeconds))
            KeyValueRow(label: "Spotlight 索引", value: "系统卷: \(sys.spotlightRootStatus) · 测试卷: \(sys.spotlightTestVolStatus)")
            VStack(alignment: .leading, spacing: 4) {
                Text("boot-args")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .padding(.top, 8)
                Text(sys.bootArgsRedacted.isEmpty ? "-" : sys.bootArgsRedacted)
                    .font(.caption.monospaced())
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
            }
        }

        SettingsCard("LaunchDaemons 守护进程") {
            if sys.daemons.isEmpty {
                Text("未检测到第三方 LaunchDaemons。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(Array(sys.daemons.enumerated()), id: \.element.id) { idx, d in
                    KeyValueRow(
                        label: d.label,
                        value: d.detail,
                        badge: d.health,
                        showDivider: idx < sys.daemons.count - 1
                    )
                }
            }
        }

        SettingsCard("已加载第三方内核扩展 (\(filteredKexts.count) / \(sys.kexts.count))") {
            TextField("筛选 kext...", text: $kextQuery)
                .textFieldStyle(.roundedBorder)
                .frame(width: 180)
        } content: {
            if filteredKexts.isEmpty {
                Text("无匹配的内核扩展。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(Array(filteredKexts.enumerated()), id: \.element.id) { idx, k in
                    KeyValueRow(
                        label: k.bundleId,
                        value: k.note.isEmpty ? "v\(k.version)" : "v\(k.version) · \(k.note)",
                        showDivider: idx < filteredKexts.count - 1
                    )
                }
            }
        }

        SettingsCard("近期诊断报告 (/Library/Logs/DiagnosticReports)") {
            if sys.recentDiagnostics.isEmpty {
                Text("近期无诊断或崩溃日志。")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            } else {
                ForEach(Array(sys.recentDiagnostics.enumerated()), id: \.element.id) { idx, item in
                    KeyValueRow(
                        label: item.fileName,
                        value: item.isKnownEarlyWindowServer ? "\(item.modifiedDate) · 已知开机初期自恢复" : item.modifiedDate,
                        badge: item.isKnownEarlyWindowServer ? .info : .warn,
                        showDivider: idx < sys.recentDiagnostics.count - 1
                    )
                }
            }
        }
    }
}
