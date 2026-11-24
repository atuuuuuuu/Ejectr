import SwiftUI

@main
struct EjectrApp: App {
    init() {
        if let i = CommandLine.arguments.firstIndex(of: "--render-art"), i + 1 < CommandLine.arguments.count {
            MainActor.assumeIsolated { ArtRenderer.run(CommandLine.arguments[i + 1]) }
            exit(0)
        }
        // `Ejectr --who /Volumes/X` prints who is holding a drive, for Terminal users and for testing.
        if let i = CommandLine.arguments.firstIndex(of: "--who"), i + 1 < CommandLine.arguments.count {
            let mount = CommandLine.arguments[i + 1]
            let holders = Holders.find(on: mount)
            print(holders.isEmpty ? "Nothing you can see is using \(mount)." : holders.map { "\($0.name) \($0.reason)" }.joined(separator: "\n"))
            exit(0)
        }
    }

    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra {
            Panel(ejector: .shared)
        } label: {
            Image(systemName: "eject.fill").accessibilityLabel("Ejectr")
        }
        .menuBarExtraStyle(.window)
    }
}

/// Opening Ejectr again (Spotlight, Finder, Launchpad) shows the same panel in a window, for menu bars so full that
/// the icon is hidden behind the notch. `--window` does the same at launch.
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var window: NSWindow?

    func applicationDidFinishLaunching(_ notification: Notification) {
        if CommandLine.arguments.contains("--window") { showWindow() }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        showWindow()
        return true
    }

    @MainActor private func showWindow() {
        if window == nil {
            let w = NSWindow(contentViewController: NSHostingController(rootView: Panel(ejector: .shared)
                // Recording mode (--window): a steady size while holders come and go, so the take never shows what's behind.
                .frame(minHeight: CommandLine.arguments.contains("--window") ? 222 : nil, alignment: .top)))
            w.title = "Ejectr"
            w.styleMask = [.titled, .closable]
            w.isReleasedWhenClosed = false
            w.center()
            window = w
        }
        NSApp.activate()
        window?.makeKeyAndOrderFront(nil)
    }
}

private struct Panel: View {
    @ObservedObject var ejector: Ejector

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Drives").font(.headline)
            if ejector.drives.isEmpty {
                Text("No drives to eject.")
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, minHeight: 44)
            }
            ForEach(ejector.drives) { drive in
                DriveRow(drive: drive, state: ejector.states[drive.id], ejector: ejector)
            }
            if let notice = ejector.notice {
                Label(notice, systemImage: "checkmark.circle.fill")
                    .foregroundStyle(.green)
                    .font(.callout)
            }
            Divider()
            HStack {
                Toggle("Launch at Login", isOn: Binding(get: { ejector.launchAtLogin }, set: { ejector.launchAtLogin = $0 }))
                    .toggleStyle(.checkbox)
                Spacer()
                Button("Quit Ejectr") { NSApp.terminate(nil) }.keyboardShortcut("q")
            }
            .font(.callout)
        }
        .padding(14)
        .frame(width: 340)
    }
}

private struct DriveRow: View {
    let drive: Drive
    let state: DriveState?
    let ejector: Ejector
    @State private var confirmForce = false

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Image(nsImage: NSWorkspace.shared.icon(forFile: drive.url.path))
                    .resizable().frame(width: 28, height: 28)
                VStack(alignment: .leading, spacing: 1) {
                    Text(drive.name).fontWeight(.medium).lineLimit(1)
                    if let capacity = drive.capacity {
                        Text(ByteCountFormatter.string(fromByteCount: Int64(capacity), countStyle: .file))
                            .font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                if state == .working {
                    ProgressView().controlSize(.small)
                } else {
                    Button { Task { await ejector.eject(drive) } } label: { Image(systemName: "eject.fill") }
                        .buttonStyle(.borderless)
                        .help("Eject \(drive.name)")
                        .accessibilityLabel("Eject \(drive.name)")
                }
            }
            switch state {
            case .blocked(let holders): blocked(holders)
            case .failed(let message):
                Text(message).font(.callout).foregroundStyle(.red).fixedSize(horizontal: false, vertical: true)
            default: EmptyView()
            }
        }
        .padding(10)
        .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(.quaternary.opacity(0.5)))
    }

    @ViewBuilder private func blocked(_ holders: [Holder]) -> some View {
        Text(holders.isEmpty ? "Something in macOS is still using this drive, usually Spotlight or Time Machine finishing up. Try again in a minute."
                             : "Can’t eject yet. In use by:")
            .font(.callout).foregroundStyle(.secondary)
            .fixedSize(horizontal: false, vertical: true)
        ForEach(holders) { holder in
            HStack(alignment: .top, spacing: 8) {
                Group {
                    if let url = holder.appURL { Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable() }
                    else { Image(systemName: "gearshape.fill").resizable().foregroundStyle(.secondary).padding(2) }
                }
                .frame(width: 20, height: 20)
                (Text(holder.name).bold() + Text(" " + holder.reason))
                    .font(.callout)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 4)
                switch holder.action {
                case .quit: Button("Quit") { Task { await ejector.resolve(holder, on: drive) } }.controlSize(.small)
                case .stop: Button("Stop") { Task { await ejector.resolve(holder, on: drive) } }.controlSize(.small)
                case .none: EmptyView()
                }
            }
        }
        HStack {
            Button("Try Again") { Task { await ejector.eject(drive) } }
            Spacer()
            Button("Eject Anyway…", role: .destructive) { confirmForce = true }
                .tint(.red)
                .buttonStyle(.borderedProminent)
        }
        .controlSize(.small)
        .confirmationDialog("Eject \(drive.name) anyway?", isPresented: $confirmForce) {
            Button("Eject Anyway", role: .destructive) { Task { await ejector.eject(drive, force: true) } }
        } message: {
            Text("Apps still using the drive may lose unsaved changes or leave files half-written.")
        }
    }
}
