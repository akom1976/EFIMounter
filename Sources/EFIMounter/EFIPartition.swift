import Foundation

/// An EFI partition found on a disk.
struct EFIPartition: Identifiable, Hashable, Sendable {
    /// BSD identifier, e.g. "disk0s1".
    let id: String
    /// Physical disk that contains it, e.g. "disk0".
    let parentDisk: String
    /// Disk name (MediaName), e.g. "Samsung SSD 970 EVO Plus 1TB".
    let diskName: String
    let size: Int64
    let isInternal: Bool
    /// GPT partition UUID (used to identify the boot EFI).
    let partitionUUID: String?
    var mountPoint: String?
    /// true if OpenCore booted the system from this EFI.
    var isBootEFI: Bool

    var isMounted: Bool { mountPoint != nil }

    var formattedSize: String {
        ByteCountFormatter.string(fromByteCount: size, countStyle: .file)
    }

    var subtitle: String {
        "\(id) · \(formattedSize) · \(mountPoint ?? tr(.notMounted))"
    }
}
