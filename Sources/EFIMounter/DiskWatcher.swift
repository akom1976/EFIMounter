import DiskArbitration
import Foundation

/// Notifies when a disk appears, disappears or changes state (mount/unmount),
/// so the list stays up to date even when you act from Terminal or Disk Utility.
final class DiskWatcher {
    private var session: DASession?
    private let onChange: () -> Void

    init(onChange: @escaping () -> Void) {
        self.onChange = onChange
        guard let session = DASessionCreate(kCFAllocatorDefault) else { return }
        self.session = session

        let context = Unmanaged.passUnretained(self).toOpaque()
        DARegisterDiskAppearedCallback(session, nil, { _, ctx in DiskWatcher.fire(ctx) }, context)
        DARegisterDiskDisappearedCallback(session, nil, { _, ctx in DiskWatcher.fire(ctx) }, context)
        DARegisterDiskDescriptionChangedCallback(session, nil, nil, { _, _, ctx in DiskWatcher.fire(ctx) }, context)
        DASessionScheduleWithRunLoop(session, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
    }

    deinit {
        if let session {
            DASessionUnscheduleFromRunLoop(session, CFRunLoopGetMain(), CFRunLoopMode.defaultMode.rawValue)
        }
    }

    private static func fire(_ context: UnsafeMutableRawPointer?) {
        guard let context else { return }
        Unmanaged<DiskWatcher>.fromOpaque(context).takeUnretainedValue().onChange()
    }
}
