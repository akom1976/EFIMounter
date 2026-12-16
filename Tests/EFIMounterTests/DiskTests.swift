import XCTest
@testable import EFIMounter

final class DiskTests: XCTestCase {
    func testIdentifiers() throws {
        try DiskService.validate("disk12s34")
        for id in ["disk0", "disk1s1\n", "disk1s1 ", "disk1s1s1", "/dev/disk1s1", "disk1s1;"] {
            XCTAssertThrowsError(try DiskService.validate(id))
        }
    }

    func testLargeStderr() throws {
        let data = try Shell.run("/bin/sh", ["-c", "/bin/dd if=/dev/zero bs=1024 count=512 >&2; printf ok"])
        XCTAssertEqual(data, Data("ok".utf8))
    }

    func testTimeout() {
        XCTAssertThrowsError(try Shell.run("/bin/sleep", ["5"], timeout: 0.1)) {
            XCTAssertEqual($0.localizedDescription, tr(.readTimeout, "5"))
        }
    }

    func testCommandError() {
        XCTAssertThrowsError(try Shell.run("/bin/sh", ["-c", "echo out; echo err >&2; exit 1"])) {
            XCTAssertEqual($0.localizedDescription, "err")
        }
    }

    func testReusedIdentifier() throws {
        let info = ["DeviceIdentifier": "disk1s1", "Content": "EFI", "DiskUUID": "ABC"]
        try DiskService.verify("disk1s1", expectedUUID: "abc", info: info)
        XCTAssertThrowsError(try DiskService.verify("disk1s1", expectedUUID: "xyz", info: info))
        XCTAssertThrowsError(try DiskService.verify("disk2s1", expectedUUID: "ABC", info: info))
        var changed = info
        changed["Content"] = "Apple_APFS"
        XCTAssertThrowsError(try DiskService.verify("disk1s1", expectedUUID: "ABC", info: changed))
    }

    func testMalformedList() {
        XCTAssertThrowsError(try DiskService.parse([:], bootUUID: nil) { _ in [:] })
    }

    func testDiscovery() throws {
        let disks: [[String: Any]] = (0...2).map { i in
            ["DeviceIdentifier": "disk\(i)", "Partitions": [
                ["DeviceIdentifier": "disk\(i)s1", "Content": i == 2 ? "c12a7328-f81f-11d2-ba4b-00a0c93ec93b" : "EFI"],
                ["Content": "Apple_APFS", "DeviceIdentifier": "disk\(i)s2"]
            ]]
        }
        let root = ["AllDisksAndPartitions": disks]
        let (list, warnings) = try DiskService.parse(root, bootUUID: "BOOT") { id in
            if !id.contains("s1") { return ["Internal": id == "disk1"] }
            return ["DeviceIdentifier": id, "Content": "EFI", "DiskUUID": id == "disk2s1" ? "boot" : id,
                    "MountPoint": id == "disk0s1" ? "/Volumes/EFI" : ""]
        }
        XCTAssertTrue(warnings.isEmpty)
        let partial = try DiskService.parse(root, bootUUID: nil) { id in
            if id == "disk1s1" { throw DiskError.commandFailed("offline") }
            return ["DeviceIdentifier": id, "Content": "EFI"]
        }
        XCTAssertEqual(partial.warnings, ["disk1s1: offline"])
        XCTAssertEqual(partial.partitions.count, 2)
        XCTAssertEqual(list.map(\.id), ["disk2s1", "disk1s1", "disk0s1"])
        XCTAssertEqual(list.map(\.isMounted), [false, false, true])
        XCTAssertEqual(list.map(\.isBootEFI), [true, false, false])
    }
}

extension DiskTests {
    func testLocalReadOnlyScan() throws {
        try XCTSkipUnless(ProcessInfo.processInfo.environment["EFI_READ_ONLY_SCAN"] == "1")
        let (list, warnings) = try DiskService.listEFIPartitions()
        print("Warnings: \(warnings.count)")
        print("EFI count: \(list.count), missing UUID: \(list.filter { $0.partitionUUID == nil }.count)")
        XCTAssertEqual(Set(list.map(\.id)).count, list.count)
    }
}
