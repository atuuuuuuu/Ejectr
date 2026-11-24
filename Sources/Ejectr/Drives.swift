import AppKit
import ServiceManagement

/// A mounted drive the user can eject: external disks, SD cards, USB sticks and disk images.
struct Drive: Identifiable, Equatable {
    let url: URL
    let name: String
    let capacity: Int?
    var id: String { url.path }
}

enum EjectResult: Equatable {
    case ejected
    /// Something has files open. `dissenter` is the process diskutil blamed, when it named one.
    case busy(dissenter: pid_t?)
    case failed(String)
}

enum Drives {
    static func list() -> [Drive] {
        let keys: [URLResourceKey] = [.volumeNameKey, .volumeIsEjectableKey, .volumeIsRemovableKey, .volumeIsInternalKey,
                                      .volumeIsLocalKey, .volumeIsRootFileSystemKey, .volumeTotalCapacityKey]
        let urls = FileManager.default.mountedVolumeURLs(includingResourceValuesForKeys: keys, options: [.skipHiddenVolumes]) ?? []
        return urls.compactMap { url in
            guard let v = try? url.resourceValues(forKeys: Set(keys)),
                  v.volumeIsRootFileSystem != true,
                  v.volumeIsLocal == true, // shortcut: network shares are left out, lsof can hang on a dead server
                  v.volumeIsEjectable == true || v.volumeIsRemovable == true || v.volumeIsInternal == false
            else { return nil }
            return Drive(url: url, name: v.volumeName ?? url.lastPathComponent, capacity: v.volumeTotalCapacity)
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    /// Ejects the whole disk the volume is on, like Finder's Eject.
    static func eject(_ mount: String) -> EjectResult {
        interpret(Shell.run("/usr/sbin/diskutil", ["eject", mount]))
    }

    /// Unmounts even while apps have files open, then ejects. Unsaved changes in those apps can be lost.
    static func forceEject(_ mount: String) -> EjectResult {
        let info = Shell.run("/usr/sbin/diskutil", ["info", "-plist", mount])
        guard let plist = try? PropertyListSerialization.propertyList(from: Data(info.output.utf8), format: nil) as? [String: Any],
              let disk = plist["ParentWholeDisk"] as? String else {
            return .failed("Couldn't find the disk for \(mount).")
        }
        let unmount = Shell.run("/usr/sbin/diskutil", ["unmountDisk", "force", "/dev/\(disk)"])
        if unmount.status != 0 { return interpret(unmount) }
        return interpret(Shell.run("/usr/sbin/diskutil", ["eject", "/dev/\(disk)"]))
    }

    static func interpret(_ result: (status: Int32, output: String)) -> EjectResult {
        if result.status == 0 { return .ejected }
        let out = result.output
        if let range = out.range(of: #"dissented by PID (\d+)"#, options: .regularExpression),
           let pid = pid_t(out[range].split(separator: " ").last ?? "") {
            return .busy(dissenter: pid)
        }
        if out.localizedCaseInsensitiveContains("could not be unmounted") || out.localizedCaseInsensitiveContains("busy") {
            return .busy(dissenter: nil)
        }
        let line = out.split(separator: "\n").last.map(String.init) ?? "diskutil exited with status \(result.status)."
        return .failed(line)
    }
}

enum DriveState: Equatable {
    case working
    case blocked([Holder])
    case failed(String)
}

@MainActor
final class Ejector: ObservableObject {
    static let shared = Ejector()

    @Published private(set) var drives: [Drive] = []
    @Published private(set) var states: [String: DriveState] = [:]
    /// "USB is safe to unplug." after the last eject.
    @Published private(set) var notice: String?

    private init() {
        refresh()
        let center = NSWorkspace.shared.notificationCenter
        for name in [NSWorkspace.didMountNotification, NSWorkspace.didUnmountNotification, NSWorkspace.didRenameVolumeNotification] {
            center.addObserver(forName: name, object: nil, queue: .main) { _ in
                MainActor.assumeIsolated { Ejector.shared.refresh() }
            }
        }
    }

    func refresh() {
        drives = Drives.list()
        let ids = Set(drives.map(\.id))
        states = states.filter { ids.contains($0.key) }
    }

    func eject(_ drive: Drive, force: Bool = false) async {
        states[drive.id] = .working
        notice = nil
        let mount = drive.url.path
        let result = await Task.detached { force ? Drives.forceEject(mount) : Drives.eject(mount) }.value
        switch result {
        case .ejected:
            states[drive.id] = nil
            notice = "\(drive.name) is safe to unplug."
            refresh()
        case .busy(let dissenter):
            let holders = await Task.detached { Holders.find(on: mount, dissenter: dissenter) }.value
            states[drive.id] = .blocked(holders)
        case .failed(let message):
            states[drive.id] = .failed(message)
        }
    }

    /// Quits or stops one holder, waits for it to exit, then tries the eject again.
    func resolve(_ holder: Holder, on drive: Drive) async {
        states[drive.id] = .working
        switch holder.action {
        case .quit: NSRunningApplication(processIdentifier: holder.id)?.terminate()
        case .stop: kill(holder.id, SIGTERM)
        case .none: break
        }
        // An app may show a "save changes?" sheet; give it up to 10 s, then retry either way.
        for _ in 0..<40 where kill(holder.id, 0) == 0 {
            try? await Task.sleep(for: .milliseconds(250))
        }
        await eject(drive)
    }

    var launchAtLogin: Bool {
        get { SMAppService.mainApp.status == .enabled }
        set {
            objectWillChange.send()
            do { try newValue ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister() }
            catch { notice = "Couldn't change Launch at Login: \(error.localizedDescription)" }
        }
    }
}
