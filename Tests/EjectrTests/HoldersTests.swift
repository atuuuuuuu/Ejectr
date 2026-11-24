import XCTest
@testable import Ejectr

final class HoldersTests: XCTestCase {
    // Real output from `lsof -w -F pcRfn /Volumes/EjTest` with a shell cd'd in and tail reading a file.
    let sample = "p444\nR416\ncsleep\nfcwd\nn/Volumes/EjTest\np445\nR416\nctail\nf3\nn/Volumes/EjTest/a.txt\n"

    func testParse() {
        XCTAssertEqual(Lsof.parse(sample), [
            OpenFiles(pid: 444, ppid: 416, command: "sleep", paths: [], cwd: true),
            OpenFiles(pid: 445, ppid: 416, command: "tail", paths: ["/Volumes/EjTest/a.txt"], cwd: false),
        ])
    }

    func testParseIgnoresGarbageAndDuplicates() {
        XCTAssertEqual(Lsof.parse("R1\nnx\npabc\n"), [])
        let files = Lsof.parse("p9\ncPreview\nf3\nn/V/a.jpg\nf4\nn/V/a.jpg\n")
        XCTAssertEqual(files.first?.paths, ["/V/a.jpg"])
    }

    func testDescribe() {
        let m = "/Volumes/X"
        XCTAssertEqual(Describe.describe(OpenFiles(pid: 1, paths: ["/Volumes/X/photo.jpg"]), mount: m), "has photo.jpg open")
        XCTAssertEqual(Describe.describe(OpenFiles(pid: 1, paths: ["/Volumes/X/a", "/Volumes/X/b"]), mount: m), "has a and b open")
        XCTAssertEqual(Describe.describe(OpenFiles(pid: 1, paths: ["/Volumes/X/a", "/b", "/c"]), mount: m), "has 3 files open, including a")
        XCTAssertEqual(Describe.describe(OpenFiles(pid: 1, cwd: true), mount: m), "is running from a folder on this drive")
    }

    func testHolderKinds() {
        let m = "/Volumes/X"
        let spotlight = Describe.holder(OpenFiles(pid: 5, command: "mds_stores"), mount: m, owner: nil)
        XCTAssertEqual(spotlight.name, "Spotlight")
        XCTAssertEqual(spotlight.action, .none)

        let preview = Describe.holder(OpenFiles(pid: 7, command: "Preview", paths: ["/Volumes/X/cat.png"]), mount: m,
                                      owner: ("Preview", 7, nil))
        XCTAssertEqual(preview.name, "Preview")
        XCTAssertEqual(preview.reason, "has cat.png open.")
        XCTAssertEqual(preview.action, .quit)

        let shell = Describe.holder(OpenFiles(pid: 8, command: "zsh", cwd: true), mount: m, owner: ("Terminal", 2, nil))
        XCTAssertEqual(shell.name, "Terminal")
        XCTAssertEqual(shell.action, .none, "never kill a user's shell")

        let job = Describe.holder(OpenFiles(pid: 9, command: "rsync", paths: ["/Volumes/X/f"]), mount: m, owner: ("Terminal", 2, nil))
        XCTAssertEqual(job.name, "rsync (Terminal)")
        XCTAssertEqual(job.action, .stop)

        let orphan = Describe.holder(OpenFiles(pid: 10, command: "node", paths: ["/Volumes/X/f"]), mount: m, owner: nil)
        XCTAssertEqual(orphan.name, "node")
        XCTAssertEqual(orphan.action, .stop)
    }

    func testInterpretDiskutil() {
        XCTAssertEqual(Drives.interpret((0, "Disk /Volumes/X ejected")), .ejected)
        let busy = "Unmount of disk5 failed: at least one volume could not be unmounted\nUnmount was dissented by PID 444 (/bin/sleep)\n"
        XCTAssertEqual(Drives.interpret((1, busy)), .busy(dissenter: 444))
        XCTAssertEqual(Drives.interpret((1, "Unmount of disk5 failed: at least one volume could not be unmounted\n")), .busy(dissenter: nil))
        XCTAssertEqual(Drives.interpret((1, "Unable to find disk for /Volumes/Nope\n")), .failed("Unable to find disk for /Volumes/Nope"))
    }
}
