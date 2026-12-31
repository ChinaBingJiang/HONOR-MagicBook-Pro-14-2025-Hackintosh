import SwiftUI
import AppKit

@main
struct AppLauncher {
    static func main() {
        let args = CommandLine.arguments
        if args.contains("--dump") || args.contains("--dump-bench") {
            let withBench = args.contains("--dump-bench")
            let (snap, bench) = SystemCollector.collectSynchronouslyForDump(withBench: withBench)
            print(DiagnosticReportFormatter.format(snap, bench: bench))
            exit(0)
        }
        Art14SwiftUIApp.main()
    }
}

struct Art14SwiftUIApp: App {
    @StateObject private var collector = SystemCollector()
    @State private var selectedTab: ComponentTab? = .overview
    @State private var copiedFeedback = false

    var body: some Scene {
        WindowGroup("MagicBook Pro 14 硬件管家") {
            NavigationSplitView {
                SidebarView(selectedTab: $selectedTab, snapshot: collector.snapshot)
                    .navigationSplitViewColumnWidth(min: 210, ideal: 232, max: 270)
            } detail: {
                DetailRouterView(
                    tab: selectedTab ?? .overview,
                    collector: collector,
                    selectedTab: $selectedTab
                )
                .navigationTitle((selectedTab ?? .overview).title)
                .toolbar {
                    ToolbarItemGroup(placement: .automatic) {
                        Toggle(isOn: $collector.autoRefreshEnabled) {
                            Label("自动刷新", systemImage: "arrow.triangle.2.circlepath")
                        }
                        .toggleStyle(.checkbox)
                        .help("每 2 秒自动刷新 CPU、内存、GPU、电池与 SMC 传感器数据")

                        Button {
                            collector.refreshAll()
                        } label: {
                            if collector.isRefreshingSlow {
                                ProgressView().controlSize(.small)
                            } else {
                                Label("刷新", systemImage: "arrow.clockwise")
                            }
                        }
                        .keyboardShortcut("r", modifiers: .command)
                        .help("立即刷新全部硬件与系统状态 (⌘R)")

                        Button {
                            copyReport()
                        } label: {
                            Label(
                                copiedFeedback ? "已复制" : "复制诊断报告",
                                systemImage: copiedFeedback ? "checkmark.circle.fill" : "doc.on.doc"
                            )
                        }
                        .keyboardShortcut("c", modifiers: [.command, .shift])
                        .help("复制已脱敏的完整硬件诊断报告 (⇧⌘C)")
                    }
                }
            }
            .frame(minWidth: 880, minHeight: 580)
            .onAppear {
                collector.start()
            }
            .onDisappear {
                collector.stop()
            }
        }
        .defaultSize(width: 1080, height: 720)
        .windowToolbarStyle(.unified)
    }

    private func copyReport() {
        let report = DiagnosticReportFormatter.format(collector.snapshot, bench: collector.benchResult)
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(report, forType: .string)
        copiedFeedback = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.8) {
            copiedFeedback = false
        }
    }
}
