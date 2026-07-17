import CoreAudio
import Foundation

/// Watches every input device's `kAudioDevicePropertyDeviceIsRunningSomewhere`
/// property. Deliberately does NOT touch AVAudioEngine/AVCaptureDevice — reading
/// this property needs no microphone (TCC) permission and triggers no recording
/// indicator, because no audio samples are ever read.
@MainActor
final class MicMonitor {
    private(set) var isBusy: Bool = false
    var onChange: ((Bool) -> Void)?

    private var deviceIDs: [AudioDeviceID] = []
    private var deviceListenerBlocks: [AudioDeviceID: AudioObjectPropertyListenerBlock] = [:]
    private var hardwareListenerBlock: AudioObjectPropertyListenerBlock?
    private let listenerQueue = DispatchQueue(label: "com.ministryofcode.busylight.miclistener")

    func start() {
        installHardwareListener()
        rebindDevices()
    }

    func stop() {
        removeAllDeviceListeners()
        if let block = hardwareListenerBlock {
            var address = AudioObjectPropertyAddress(
                mSelector: kAudioHardwarePropertyDevices,
                mScope: kAudioObjectPropertyScopeGlobal,
                mElement: kAudioObjectPropertyElementMain
            )
            AudioObjectRemovePropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, listenerQueue, block)
            hardwareListenerBlock = nil
        }
    }

    private func installHardwareListener() {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            Task { @MainActor in
                self?.rebindDevices()
            }
        }
        hardwareListenerBlock = block
        AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject), &address, listenerQueue, block)
    }

    private func rebindDevices() {
        removeAllDeviceListeners()
        deviceIDs = Self.inputDeviceIDs()
        for id in deviceIDs {
            installRunningListener(for: id)
        }
        recomputeBusy()
    }

    private func removeAllDeviceListeners() {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceIsRunningSomewhere,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        for (id, block) in deviceListenerBlocks {
            AudioObjectRemovePropertyListenerBlock(id, &address, listenerQueue, block)
        }
        deviceListenerBlocks.removeAll()
        deviceIDs.removeAll()
    }

    private func installRunningListener(for id: AudioDeviceID) {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceIsRunningSomewhere,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            Task { @MainActor in
                self?.recomputeBusy()
            }
        }
        deviceListenerBlocks[id] = block
        AudioObjectAddPropertyListenerBlock(id, &address, listenerQueue, block)
    }

    private func recomputeBusy() {
        let busy = deviceIDs.contains { Self.isRunningSomewhere($0) }
        if busy != isBusy {
            isBusy = busy
            onChange?(busy)
        }
    }

    // MARK: - CoreAudio queries

    static func inputDeviceIDs() -> [AudioDeviceID] {
        var propertySize: UInt32 = 0
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        let systemObject = AudioObjectID(kAudioObjectSystemObject)
        guard AudioObjectGetPropertyDataSize(systemObject, &address, 0, nil, &propertySize) == noErr else {
            return []
        }
        let count = Int(propertySize) / MemoryLayout<AudioDeviceID>.size
        var deviceIDs = [AudioDeviceID](repeating: 0, count: count)
        guard AudioObjectGetPropertyData(systemObject, &address, 0, nil, &propertySize, &deviceIDs) == noErr else {
            return []
        }
        return deviceIDs.filter { hasInputChannels($0) }
    }

    static func hasInputChannels(_ id: AudioDeviceID) -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreamConfiguration,
            mScope: kAudioObjectPropertyScopeInput,
            mElement: kAudioObjectPropertyElementMain
        )
        var propertySize: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(id, &address, 0, nil, &propertySize) == noErr, propertySize > 0 else {
            return false
        }
        let bufferListPointer = UnsafeMutablePointer<AudioBufferList>.allocate(capacity: Int(propertySize))
        defer { bufferListPointer.deallocate() }
        guard AudioObjectGetPropertyData(id, &address, 0, nil, &propertySize, bufferListPointer) == noErr else {
            return false
        }
        let bufferList = UnsafeMutableAudioBufferListPointer(bufferListPointer)
        return bufferList.contains { $0.mNumberChannels > 0 }
    }

    static func isRunningSomewhere(_ id: AudioDeviceID) -> Bool {
        var address = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceIsRunningSomewhere,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: kAudioObjectPropertyElementMain
        )
        var running: UInt32 = 0
        var propertySize = UInt32(MemoryLayout<UInt32>.size)
        guard AudioObjectGetPropertyData(id, &address, 0, nil, &propertySize, &running) == noErr else {
            return false
        }
        return running != 0
    }
}
