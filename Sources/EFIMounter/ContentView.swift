import ServiceManagement
import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var store: EFIStore
    @AppStorage("openAfterMount") private var openAfterMount = true
    @AppStorage(AppLanguage.defaultsKey) private var language = AppLanguage.system.rawValue
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(tr(.partitionsTitle)).font(.headline)
                Spacer()
                Button {
                    store.refresh()
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
                .help(tr(.refresh))
            }

            if store.partitions.isEmpty && store.scanError == nil {
                Text(store.isLoading ? tr(.searching) : tr(.noneFound))
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .center)
                    .padding(.vertical, 12)
            } else {
                ForEach(store.partitions) { partition in
                    PartitionRow(partition: partition)
                }
            }

            if let error = store.lastError ?? store.scanError {
                Label(error, systemImage: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundStyle(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Divider()

            Toggle(tr(.openAfterMount), isOn: $openAfterMount)
            Toggle(tr(.launchAtLogin), isOn: Binding(
                get: { launchAtLogin },
                set: { enabled in
                    do {
                        if enabled {
                            try SMAppService.mainApp.register()
                        } else {
                            try SMAppService.mainApp.unregister()
                        }
                    } catch {
                        store.lastError = tr(.launchAtLoginError, error.localizedDescription)
                    }
                    launchAtLogin = SMAppService.mainApp.status == .enabled
                }
            ))
            .onAppear { launchAtLogin = SMAppService.mainApp.status == .enabled }

            Picker(tr(.language), selection: $language) {
                ForEach(AppLanguage.allCases) { lang in
                    Text(lang.displayName).tag(lang.rawValue)
                }
            }
            .pickerStyle(.menu)

            HStack {
                if let version = store.openCoreVersion {
                    Text("OpenCore \(version)")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                Button(tr(.unmountAll)) { store.unmountAll() }
                    .disabled(!store.hasMounted || store.isLoading || !store.busy.isEmpty)
                Button(tr(.quit)) { NSApp.terminate(nil) }
            }
            .controlSize(.small)
        }
        .padding(14)
        .frame(width: 380)
        // Rebuild every view when the language changes so all strings update at once.
        .id(language)
    }
}

struct PartitionRow: View {
    let partition: EFIPartition
    @EnvironmentObject private var store: EFIStore

    var body: some View {
        let isBusy = store.busy.contains(partition.id)

        HStack(spacing: 10) {
            Image(systemName: partition.isInternal ? "internaldrive" : "externaldrive")
                .font(.title2)
                .foregroundStyle(partition.isMounted ? Color.accentColor : Color.secondary)
                .frame(width: 28)

            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(partition.diskName)
                        .fontWeight(.medium)
                        .lineLimit(1)
                        .truncationMode(.middle)
                    if partition.isBootEFI {
                        Text(tr(.boot))
                            .font(.caption2.bold())
                            .padding(.horizontal, 5)
                            .padding(.vertical, 1)
                            .background(Capsule().fill(Color.green.opacity(0.2)))
                            .foregroundStyle(.green)
                            .help(tr(.bootHelp))
                    }
                }
                Text(partition.subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 4)

            if isBusy {
                ProgressView().controlSize(.small)
            } else {
                if let mountPoint = partition.mountPoint {
                    Button {
                        store.open(mountPoint)
                    } label: {
                        Image(systemName: "folder")
                    }
                    .buttonStyle(.borderless)
                    .help(tr(.openInFinder))
                }
                Button(partition.isMounted ? tr(.unmount) : tr(.mount)) {
                    store.toggle(partition)
                }
                .controlSize(.small)
                .disabled(store.isLoading || !store.busy.isEmpty)
            }
        }
        .padding(8)
        .background(RoundedRectangle(cornerRadius: 8).fill(Color.primary.opacity(0.05)))
        .contextMenu {
            Button(tr(.copyIdentifier, partition.id)) { store.copyIdentifier(partition) }
            if partition.isMounted {
                Button(tr(.forceUnmount)) { store.unmount(partition, force: true) }
                    .disabled(store.isLoading || !store.busy.isEmpty)
            }
        }
    }
}
