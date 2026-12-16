import Foundation

enum DiskError: LocalizedError {
    case invalidIdentifier(String)
    case commandFailed(String)
    case cancelled

    var errorDescription: String? {
        switch self {
        case .invalidIdentifier(let id):
            return tr(.invalidIdentifier, id)
        case .commandFailed(let message):
            return message
        case .cancelled:
            return tr(.cancelled)
        }
    }
}

// MARK: - Command execution

// The group publishes the reader's single write before result() accesses it.
private final class PipeReader: @unchecked Sendable {
    private let group = DispatchGroup()
    private var data = Data()

    init(_ handle: FileHandle) {
        DispatchQueue.global().async(group: group) { self.data = handle.readDataToEndOfFile() }
    }

    func result() -> Data {
        group.wait()
        return data
    }
}

enum Shell {
    /// Runs a program and returns its stdout. Throws if the exit status is non-zero.
    @discardableResult
    static func run(_ path: String, _ args: [String], timeout: TimeInterval? = nil) throws -> Data {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: path)
        process.arguments = args
        let out = Pipe()
        let err = Pipe()
        process.standardOutput = out
        process.standardError = err

        let finished = DispatchSemaphore(value: 0)
        process.terminationHandler = { _ in finished.signal() }
        try process.run()
        // Drain both pipes concurrently so a full stderr cannot block stdout EOF.
        let output = PipeReader(out.fileHandleForReading)
        let errors = PipeReader(err.fileHandleForReading)
        if let timeout, finished.wait(timeout: .now() + timeout) == .timedOut {
            if process.isRunning { process.terminate() }
            throw DiskError.commandFailed(tr(.readTimeout, args.last ?? path))
        }
        let errData = errors.result()
        let outData = output.result()
        process.waitUntilExit()

        guard process.terminationStatus == 0 else {
            let message = [errData, outData]
                .compactMap { String(data: $0, encoding: .utf8) }
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .first { !$0.isEmpty } ?? tr(.commandFailed, process.terminationStatus)
            throw DiskError.commandFailed(message)
        }
        return outData
    }

    /// Runs a command as administrator through the standard macOS authentication dialog.
    /// `command` must already be validated: it contains no quotes and no free-form input.
    static func runPrivileged(_ command: String, prompt: String) throws {
        // The prompt is localized text: escape it for an AppleScript string literal.
        let safePrompt = prompt
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        let script = "do shell script \"\(command)\" with prompt \"\(safePrompt)\" with administrator privileges"
        do {
            try run("/usr/bin/osascript", ["-e", script])
        } catch DiskError.commandFailed(let message) where message.hasSuffix("(-128)") {
            throw DiskError.cancelled
        }
    }
}

// MARK: - Disk operations

enum DiskService {
    private static let diskutil = "/usr/sbin/diskutil"
    private static let efiGUID = "C12A7328-F81F-11D2-BA4B-00A0C93EC93B"
    private static let openCoreGUID = "4D1FDA02-38C7-4A6A-9CC6-4BCCA8B30102"

    // Listing

    static func listEFIPartitions() throws -> (partitions: [EFIPartition], warnings: [String]) {
        let root = try plist(["list", "-plist"])
        return try parse(root, bootUUID: bootPartitionUUID()) { try plist(["info", "-plist", $0]) }
    }

    static func parse(_ root: [String: Any], bootUUID: String?,
                      readInfo: (String) throws -> [String: Any]) throws -> (partitions: [EFIPartition], warnings: [String]) {
        guard let disks = root["AllDisksAndPartitions"] as? [[String: Any]] else { throw DiskError.commandFailed(tr(.invalidList)) }

        var warnings: [String] = []
        var seen = Set<String>()
        var result: [EFIPartition] = []

        for disk in disks {
            guard let diskID = disk["DeviceIdentifier"] as? String,
                  let parts = disk["Partitions"] as? [[String: Any]] else { continue }

            let efiParts = parts.filter { isEFI($0["Content"] as? String) }
            guard !efiParts.isEmpty else { continue }

            let diskInfo = (try? readInfo(diskID)) ?? [:]
            let mediaName = (diskInfo["MediaName"] as? String).flatMap { $0.isEmpty ? nil : $0 } ?? diskID
            let isInternal = diskInfo["Internal"] as? Bool ?? true

            for part in efiParts {
                guard let id = part["DeviceIdentifier"] as? String else { continue }
                try validate(id)
                guard seen.insert(id).inserted else { throw DiskError.commandFailed(tr(.invalidList)) }
                let info: [String: Any]
                do {
                    info = try readInfo(id)
                    try verify(id, expectedUUID: part["DiskUUID"] as? String, info: info)
                } catch {
                    warnings.append("\(id): \(error.localizedDescription)")
                    continue
                }
                let mountPoint = (info["MountPoint"] as? String).flatMap { $0.isEmpty ? nil : $0 }
                let uuid = ((info["DiskUUID"] as? String) ?? (part["DiskUUID"] as? String))?.uppercased()
                let size = (part["Size"] as? NSNumber)?.int64Value ?? 0

                result.append(EFIPartition(
                    id: id,
                    parentDisk: diskID,
                    diskName: mediaName,
                    size: size,
                    isInternal: isInternal,
                    partitionUUID: uuid,
                    mountPoint: mountPoint,
                    isBootEFI: uuid != nil && uuid == bootUUID
                ))
            }
        }

        result.sort {
            if $0.isBootEFI != $1.isBootEFI { return $0.isBootEFI }
            if $0.isInternal != $1.isInternal { return $0.isInternal }
            return $0.id.localizedStandardCompare($1.id) == .orderedAscending
        }
        return (result, warnings)
    }

    // Mount / Unmount

    static func mount(_ partition: EFIPartition) throws {
        let id = try checkedID(partition)
        try Shell.runPrivileged(
            "\(diskutil) mount \(id)",
            prompt: tr(.mountPrompt, id)
        )
    }

    static func unmount(_ partition: EFIPartition, force: Bool = false) throws {
        let id = try checkedID(partition)
        let args = force ? ["unmount", "force", id] : ["unmount", id]
        do {
            // Try without privileges first: this often works and avoids a password prompt.
            try Shell.run(diskutil, args)
        } catch DiskError.commandFailed {
            _ = try checkedID(partition)
            try Shell.runPrivileged(
                ([diskutil] + args).joined(separator: " "),
                prompt: tr(.unmountPrompt, id)
            )
        }
    }

    // OpenCore

    /// UUID of the partition OpenCore booted the system from (if any).
    static func bootPartitionUUID() -> String? {
        guard let value = nvram("\(openCoreGUID):boot-path") else { return nil }
        let pattern = #"GPT,[0-9A-Fa-f]{8}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{4}-[0-9A-Fa-f]{12}"#
        guard let range = value.range(of: pattern, options: .regularExpression) else { return nil }
        return String(value[range].dropFirst(4)).uppercased()
    }

    static func openCoreVersion() -> String? {
        nvram("\(openCoreGUID):opencore-version")
    }

    // Helpers

    private static func checkedID(_ partition: EFIPartition) throws -> String {
        let id = partition.id
        try validate(id)
        guard let uuid = partition.partitionUUID, UUID(uuidString: uuid) != nil else {
            throw DiskError.commandFailed(tr(.diskChanged, id))
        }
        try verify(id, expectedUUID: uuid, info: plist(["info", "-plist", id]))
        return id
    }

    static func verify(_ id: String, expectedUUID: String?, info: [String: Any]) throws {
        guard info["DeviceIdentifier"] as? String == id,
              isEFI(info["Content"] as? String),
              expectedUUID == nil || expectedUUID?.uppercased() == (info["DiskUUID"] as? String)?.uppercased()
        else { throw DiskError.commandFailed(tr(.diskChanged, id)) }
    }

    static func validate(_ id: String) throws {
        guard id.range(of: #"^disk[0-9]+s[0-9]+\z"#, options: .regularExpression) != nil else {
            throw DiskError.invalidIdentifier(id)
        }
    }

    private static func isEFI(_ content: String?) -> Bool {
        guard let content else { return false }
        return content == "EFI" || content.uppercased() == efiGUID
    }

    private static func plist(_ args: [String]) throws -> [String: Any] {
        let data = try Shell.run(diskutil, args, timeout: 5)
        let object = try PropertyListSerialization.propertyList(from: data, format: nil)
        return object as? [String: Any] ?? [:]
    }

    private static func nvram(_ key: String) -> String? {
        guard let data = try? Shell.run("/usr/sbin/nvram", [key], timeout: 3),
              let text = String(data: data, encoding: .utf8),
              let tab = text.firstIndex(of: "\t") else { return nil }
        let value = text[text.index(after: tab)...]
            .replacingOccurrences(of: "%00", with: "")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return value.isEmpty ? nil : value
    }
}
