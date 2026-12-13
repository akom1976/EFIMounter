import AppKit
import Foundation

@MainActor
final class EFIStore: ObservableObject {
    @Published private(set) var partitions: [EFIPartition] = []
    @Published private(set) var busy: Set<String> = []
    @Published private(set) var isLoading = false
    @Published var lastError: String?
    @Published private(set) var openCoreVersion: String?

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
            await load()
        }
    }

    func load() async {
        isLoading = true
        defer { isLoading = false }
        do {
            let (list, version) = try await Task.detached {
                (try DiskService.listEFIPartitions(), DiskService.openCoreVersion())
            }.value
            partitions = list
            openCoreVersion = version
        } catch {
            lastError = error.localizedDescription
        }
    }

    // MARK: - Actions

    func toggle(_ partition: EFIPartition) {
        partition.isMounted ? unmount(partition) : mount(partition)
    }

    func mount(_ partition: EFIPartition) {
        let id = partition.id
        Task {
            guard await perform(id, { try DiskService.mount(id) }) else { return }
            if openAfterMount, let mp = partitions.first(where: { $0.id == id })?.mountPoint {
                open(mp)
            }
        }
    }

    func unmount(_ partition: EFIPartition, force: Bool = false) {
        let id = partition.id
        Task { await perform(id, { try DiskService.unmount(id, force: force) }) }
    }

    func unmountAll() {
        let ids = partitions.filter(\.isMounted).map(\.id)
        Task {
            for id in ids {
                await perform(id, { try DiskService.unmount(id) })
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

    @discardableResult
    private func perform(_ id: String, _ operation: @escaping @Sendable () throws -> Void) async -> Bool {
        busy.insert(id)
        defer { busy.remove(id) }
        do {
            try await Task.detached { try operation() }.value
            lastError = nil
            await load()
            return true
        } catch DiskError.cancelled {
            return false
        } catch {
            lastError = "\(id): \(error.localizedDescription)"
            await load()
            return false
        }
    }
}
