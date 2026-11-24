import AppKit
import Darwin

/// One process that has something open on a drive, as `lsof -F pcRfn` reports it.
struct OpenFiles: Equatable {
    var pid: pid_t
    var ppid: pid_t = 0
    var command = ""
    /// Files the process has open on the drive (full paths).
    var paths: [String] = []
    /// The process's working directory is on the drive (a shell `cd`'d into it, or a program started there).
    var cwd = false
}

enum Lsof {
    /// Parses `lsof -F pcRfn` output: a `p` line starts a process, an `f` line starts a file, `n` names it.
    static func parse(_ output: String) -> [OpenFiles] {
        var result: [OpenFiles] = []
        var fd = ""
        for line in output.split(separator: "\n") {
            guard let tag = line.first else { continue }
            let value = String(line.dropFirst())
            if tag == "p" {
                if let pid = pid_t(value) { result.append(OpenFiles(pid: pid)) }
                continue
            }
            guard !result.isEmpty else { continue }
            let last = result.count - 1
            switch tag {
            case "R": result[last].ppid = pid_t(value) ?? 0
            case "c": result[last].command = value
            case "f": fd = value
            case "n":
                if fd == "cwd" { result[last].cwd = true }
                else if !result[last].paths.contains(value) { result[last].paths.append(value) }
            default: continue
            }
        }
        return result
    }

    /// Every process the current user can see that has files open on the volume mounted at `mount`.
    static func openFiles(on mount: String) -> [OpenFiles] {
        // A mount point argument makes lsof list the whole file system. Exit 1 just means "nothing open".
        let out = Shell.run("/usr/sbin/lsof", ["-w", "-F", "pcRfn", mount], timeout: 8).output
        return parse(out).filter { $0.pid != getpid() }
    }
}

/// Something holding a drive, ready to show: who, why, and what Ejectr can do about it.
struct Holder: Identifiable, Equatable {
    enum Action: Equatable {
        /// A regular app: ask it to quit, so it can save its work first.
        case quit
        /// A background or command-line process: send it SIGTERM.
        case stop
        /// Part of macOS (Spotlight, Time Machine, Finder): wait or eject anyway.
        case none
    }

    /// The process to act on.
    let id: pid_t
    let name: String
    let reason: String
    let action: Action
    /// The app whose icon to show, when there is one.
    var appURL: URL?
}

enum Describe {
    /// macOS processes that commonly hold drives, matched on the start of the process name
    /// (lsof cuts names to 15 characters). Each gets a friendly name and a reason.
    static let system: [(prefix: String, name: String, reason: String)] = [
        ("mds", "Spotlight", "is indexing this drive. It usually lets go within a minute."),
        ("mdworker", "Spotlight", "is indexing this drive. It usually lets go within a minute."),
        ("mdsync", "Spotlight", "is indexing this drive. It usually lets go within a minute."),
        ("corespotlight", "Spotlight", "is indexing this drive. It usually lets go within a minute."),
        ("QuickLook", "Quick Look", "is making file previews. It usually lets go within a minute."),
        ("quicklook", "Quick Look", "is making file previews. It usually lets go within a minute."),
        ("com.apple.quicklook", "Quick Look", "is making file previews. It usually lets go within a minute."),
        ("backupd", "Time Machine", "is backing up to this drive. Wait for it to finish."),
        ("fseventsd", "macOS", "is recording file changes on this drive."),
        ("revisiond", "macOS", "is saving document versions on this drive."),
        ("photolibraryd", "Photos", "has a library on this drive open."),
        ("Finder", "Finder", "is still copying, opening or previewing something on this drive."),
    ]

    static let terminals: Set<String> = ["Terminal", "iTerm2", "iTerm", "Ghostty", "Warp", "kitty", "Alacritty", "WezTerm", "Hyper", "Tabby"]

    /// Builds the sentence for one process. `owner` is the app the process belongs to (itself, or an app above it
    /// in the parent chain, such as Terminal for a shell), when one was found.
    static func holder(_ files: OpenFiles, mount: String, owner: (name: String, pid: pid_t, url: URL?)?) -> Holder {
        let command = files.command
        if let known = system.first(where: { command.hasPrefix($0.prefix) }) {
            return Holder(id: files.pid, name: known.name, reason: known.reason, action: .none)
        }
        let what = describe(files, mount: mount)
        guard let owner else {
            return Holder(id: files.pid, name: command, reason: "\(what).", action: .stop)
        }
        if owner.pid == files.pid {
            return Holder(id: files.pid, name: owner.name, reason: "\(what).", action: .quit, appURL: owner.url)
        }
        // Never offer to kill a shell: the user may have work in that window.
        if terminals.contains(owner.name), isShell(command) {
            return Holder(id: files.pid, name: owner.name,
                          reason: "has a window open inside this drive. Type cd ~ there, or close the window.",
                          action: .none, appURL: owner.url)
        }
        return Holder(id: files.pid, name: "\(command) (\(owner.name))", reason: "\(what).", action: .stop, appURL: owner.url)
    }

    static func isShell(_ command: String) -> Bool {
        ["zsh", "bash", "sh", "fish", "tcsh", "csh", "ksh", "nu", "login", "-zsh", "-bash"].contains(command)
    }

    /// "has photo.jpg open", "has 3 files open", "is running from a folder on this drive".
    static func describe(_ files: OpenFiles, mount: String) -> String {
        let names = files.paths.map { path -> String in
            path == mount ? "the drive itself" : (path as NSString).lastPathComponent
        }
        switch names.count {
        case 0: return files.cwd ? "is running from a folder on this drive" : "is using this drive"
        case 1: return "has \(names[0]) open"
        case 2: return "has \(names[0]) and \(names[1]) open"
        default: return "has \(names.count) files open, including \(names[0])"
        }
    }
}

/// Finds who is holding a drive and turns it into `Holder`s.
enum Holders {
    static func find(on mount: String, dissenter: pid_t? = nil) -> [Holder] {
        var files = Lsof.openFiles(on: mount)
        // diskutil names the dissenting process even when it belongs to root, which lsof can't see without sudo.
        if let dissenter, !files.contains(where: { $0.pid == dissenter }) {
            files.append(OpenFiles(pid: dissenter, ppid: Proc.parent(dissenter) ?? 0, command: Proc.name(dissenter) ?? "PID \(dissenter)"))
        }
        let holders = files.map { Describe.holder($0, mount: mount, owner: owner(of: $0.pid)) }
        // One line per sentence: Spotlight runs several workers at once.
        var seen = Set<String>()
        return holders.filter { seen.insert($0.name + $0.reason).inserted }
    }

    /// The app a process belongs to: the first process up the parent chain that macOS knows as an app.
    static func owner(of pid: pid_t) -> (name: String, pid: pid_t, url: URL?)? {
        var current = pid
        for _ in 0..<12 {
            // Regular and menu bar apps count; background-only agents don't, so their own name shows instead.
            if let app = NSRunningApplication(processIdentifier: current), app.activationPolicy != .prohibited,
               let name = app.localizedName {
                return (name, current, app.bundleURL)
            }
            guard let parent = Proc.parent(current), parent > 1 else { return nil }
            current = parent
        }
        return nil
    }
}

/// Small wrappers over libproc and sysctl.
enum Proc {
    static func parent(_ pid: pid_t) -> pid_t? {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, pid]
        guard sysctl(&mib, 4, &info, &size, nil, 0) == 0, size > 0 else { return nil }
        return info.kp_eproc.e_ppid
    }

    static func name(_ pid: pid_t) -> String? {
        var buffer = [CChar](repeating: 0, count: Int(MAXPATHLEN) * 4)
        guard proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 else { return nil }
        return (String(cString: buffer) as NSString).lastPathComponent
    }
}

enum Shell {
    /// Runs a program and returns its exit status and combined output. Kills it after `timeout` seconds.
    static func run(_ path: String, _ args: [String], timeout: TimeInterval = 30) -> (status: Int32, output: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = args
        let pipe = Pipe()
        process.standardOutput = pipe
        process.standardError = pipe
        do { try process.run() } catch { return (-1, error.localizedDescription) }
        let timer = DispatchWorkItem { if process.isRunning { process.terminate() } }
        DispatchQueue.global().asyncAfter(deadline: .now() + timeout, execute: timer)
        let data = pipe.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        timer.cancel()
        return (process.terminationStatus, String(decoding: data, as: UTF8.self))
    }
}
