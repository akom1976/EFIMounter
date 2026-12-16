import AppKit
import Foundation

@MainActor
final class EFIStore: ObservableObject {
    @Published private(set) var partitions: [EFIPartition] = []
    @Published private(set) var busy: Set<String> = []
    @Published private(set) var isLoading = false
    @Published var lastError: String?
    @Published private(set) var openCoreVersion: String?

    @Published private(set) var scanError: String?
    private var pendingRefresh = false
    private var watcher: DiskWatcher?
    private var refreshTask: Task<Void, Never>?

    var hasMounted: Bool { partitions.contains { $0.isMounted } }

    private var openAfterMount: Bool {
        UserDefaults.standard.bool(forKey: "openAfterMount")
    }

    init() {
        UserDefaults.standard.register(defaults: ["openAfterMount": true])
        watcher = DiskWatcher { [weak self] in
            Task { @MainActor in self?.refresh() }
        }
        refresh()
    }

    /// Reloads the list (with a short delay to coalesce bursts of events).
    func refresh() {
        refreshTask?.cancel()
        refreshTask = Task {
            try? await Task.sleep(nanoseconds: 300_000_000)
            guard !Task.isCancelled else { return }
            if isLoading || !busy.isEmpty {
                pendingRefresh = true
            } else {
                await load()
            }
        }
    }

    private func load() async {
        pendingRefresh = false
        isLoading = true
        defer {
            isLoading = false
            if pendingRefresh { refresh() }
        }
        do {
            let (list, version) = try await Task.detached {
                (try DiskService.listEFIPartitions(), DiskService.openCoreVersion())
            }.value
            scanError = list.warnings.isEmpty ? nil : list.warnings.joined(separator: "\n")
            partitions = list.partitions
            openCoreVersion = version
        } catch {
            scanError = error.localizedDescription
            partitions = []
        }
    }

    // MARK: - Actions

    func toggle(_ partition: EFIPartition) {
        partition.isMounted ? unmount(partition) : mount(partition)
    }

    func mount(_ partition: EFIPartition) {
        run([partition], mounting: true)
    }

    func unmount(_ partition: EFIPartition, force: Bool = false) {
        run([partition], force: force)
    }

    func unmountAll() {
        run(partitions.filter(\.isMounted))
    }

    private func run(_ targets: [EFIPartition], mounting: Bool = false, force: Bool = false) {
        guard !isLoading, busy.isEmpty, !targets.isEmpty else { return }
        busy = Set(targets.map(\.id))
        lastError = nil
        Task {
            defer { busy.removeAll() }
            var failures: [String] = []
            for target in targets {
                do {
                    try await Task.detached {
                        if mounting {
                            try DiskService.mount(target)
                        } else {
                            try DiskService.unmount(target, force: force)
                        }
                    }.value
                } catch DiskError.cancelled {
                    lastError = failures.isEmpty ? nil : failures.joined(separator: "\n")
                    await load()
                    return
                } catch {
                    failures.append("\(target.id): \(error.localizedDescription)")
                }
            }
            if !failures.isEmpty { lastError = failures.joined(separator: "\n") }
            await load()
            if mounting, failures.isEmpty, openAfterMount,
               let target = targets.first,
               let mp = partitions.first(where: {
                   $0.id == target.id && $0.partitionUUID == target.partitionUUID
               })?.mountPoint {
                open(mp)
            }
        }
    }

    func open(_ mountPoint: String) {
        NSWorkspace.shared.open(URL(fileURLWithPath: mountPoint))
    }

    func copyIdentifier(_ partition: EFIPartition) {
        NSPasteboard.general.clearContents()
        NSPasteboard.general.setString(partition.id, forType: .string)
    }
}
