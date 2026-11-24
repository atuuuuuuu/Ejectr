import XCTest
@testable import Ejectr

/// Mounts a real disk image, holds it busy, and ejects it. Opt-in: `EJECTR_IT=1 swift test`.
final class EjectIntegrationTests: XCTestCase {
    func testBusyThenForceEject() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["EJECTR_IT"] == "1", "set EJECTR_IT=1 to mount a test disk")
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }
        let dmg = dir.appendingPathComponent("t.dmg").path
        let name = "EjectrIT\(Int.random(in: 1000...9999))"
        XCTAssertEqual(Shell.run("/usr/bin/hdiutil", ["create", "-size", "10m", "-fs", "APFS", "-volname", name, dmg]).status, 0)
        XCTAssertEqual(Shell.run("/usr/bin/hdiutil", ["attach", dmg]).status, 0)
        let mount = "/Volumes/\(name)"
        FileManager.default.createFile(atPath: mount + "/notes.txt", contents: Data("hi".utf8))

        XCTAssertTrue(Drives.list().contains { $0.url.path == mount }, "disk images show up as drives")

        // tail keeps notes.txt open, like an app with a document open.
        let tail = Process()
        tail.executableURL = URL(fileURLWithPath: "/usr/bin/tail")
        tail.arguments = ["-f", mount + "/notes.txt"]
        tail.standardOutput = FileHandle.nullDevice
        try tail.run()
        defer { tail.terminate() }
        Thread.sleep(forTimeInterval: 0.5)

        guard case .busy(let dissenter) = Drives.eject(mount) else { return XCTFail("eject should be blocked") }
        XCTAssertEqual(dissenter, tail.processIdentifier)
        let holders = Holders.find(on: mount, dissenter: dissenter)
        XCTAssertTrue(holders.contains { $0.id == tail.processIdentifier && $0.reason == "has notes.txt open." }, "\(holders)")

        XCTAssertEqual(Drives.forceEject(mount), .ejected)
        XCTAssertFalse(FileManager.default.fileExists(atPath: mount))
    }
}
