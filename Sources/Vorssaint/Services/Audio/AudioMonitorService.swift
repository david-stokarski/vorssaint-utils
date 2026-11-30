// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import AVFoundation
import Combine
import CoreAudio
import Foundation
import os

/// A device as the monitor sees it: every input and output channel, plus the
/// per-buffer layout its IOProc receives.
struct AudioMonitorDevice: Identifiable, Equatable {
    let uid: String
    let name: String
    let inputs: [AudioMonitorChannel]
    let outputs: [AudioMonitorChannel]
    let inputLayout: [Int]
    let outputLayout: [Int]
    /// False when a stream is not 32-bit float, which the render path assumes.
    let floatStreams: Bool
    fileprivate let audioObjectID: AudioObjectID

    var id: String { uid }
    var canMonitor: Bool { floatStreams && !inputs.isEmpty && !outputs.isEmpty }
}

/// Sends chosen input channels of one audio device straight to its own
/// output channels: software direct monitoring. One IOProc on the device
/// receives the input and fills the output in the same cycle, so the added
/// latency is just the device's own buffer.
final class AudioMonitorService: ObservableObject {
    static let shared = AudioMonitorService()

    @Published private(set) var devices: [AudioMonitorDevice] = []
    @Published private(set) var selectedDeviceUID: String?
    @Published private(set) var routes: Set<AudioMonitorRoute> = []
    @Published private(set) var isMonitoring = false
    @Published private(set) var gain: Double
    @Published private(set) var inputLevels: [Float] = []
    @Published private(set) var lastError: String?
    @Published private(set) var microphoneDenied = false

    var selectedDevice: AudioMonitorDevice? {
        devices.first { $0.uid == selectedDeviceUID }
    }

    private let halQueue = DispatchQueue(label: "com.vorssaint.utils.audiomonitor.hal", qos: .userInitiated)
    private let render = AudioMonitorRenderState()
    private var devicesListener: AudioObjectPropertyListenerBlock?
    private var configurationListener: (device: AudioObjectID, block: AudioObjectPropertyListenerBlock)?
    private var running: (device: AudioObjectID, proc: AudioDeviceIOProcID)?
    private var levelTimer: Timer?
    private var refreshGeneration = 0
    /// The device whose saved routes `routes` holds.
    private var loadedRoutesUID: String?

    private init() {
        let stored = UserDefaults.standard.object(forKey: DefaultsKey.audioMonitorGain) as? Double
        gain = min(max(stored ?? 1, 0), 1)
        selectedDeviceUID = UserDefaults.standard.string(forKey: DefaultsKey.audioMonitorDeviceUID)
    }

    // MARK: - Lifecycle

    /// The monitor lives in the Volume mixer card; it goes away with it.
    func syncWithPreferences() {
        if !AppFeature.mixer.isAvailable { stop() }
    }

    /// Starts watching the device list. Called when the monitor UI appears.
    func start() {
        if devicesListener == nil {
            let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
                DispatchQueue.main.async { self?.refreshDevices() }
            }
            var address = Self.address(kAudioHardwarePropertyDevices)
            if AudioObjectAddPropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject),
                                                   &address, halQueue, block) == noErr {
                devicesListener = block
            }
        }
        refreshDevices()
    }

    /// Stops monitoring and every listener.
    func stop() {
        stopMonitoring()
        if let block = devicesListener {
            var address = Self.address(kAudioHardwarePropertyDevices)
            AudioObjectRemovePropertyListenerBlock(AudioObjectID(kAudioObjectSystemObject),
                                                   &address, halQueue, block)
            devicesListener = nil
        }
        refreshGeneration += 1
    }

    // MARK: - Devices

    func refreshDevices() {
        refreshGeneration += 1
        let generation = refreshGeneration
        halQueue.async { [weak self] in
            let found = Self.readDevices()
            DispatchQueue.main.async {
                guard let self, generation == self.refreshGeneration else { return }
                self.apply(devices: found)
            }
        }
    }

    private func apply(devices found: [AudioMonitorDevice]) {
        let previous = selectedDevice
        if devices != found { devices = found }
        let resolved = AudioMonitorSupport.preferredDeviceUID(
            // The saved choice, not the shown one, so a device unplugged and
            // plugged back in comes back as the selection.
            savedUID: UserDefaults.standard.string(forKey: DefaultsKey.audioMonitorDeviceUID),
            devices: found.map { ($0.uid, $0.inputs.count, $0.outputs.count) },
            currentInputUID: AudioInputDeviceManager.shared.currentInputDeviceUID)
        guard resolved == selectedDeviceUID else {
            // The saved device is gone (or nothing was saved). Show a
            // fallback, but never carry monitoring over to it: sending a
            // microphone to a different device's speakers unasked can howl.
            selectDevice(resolved, persist: false)
            return
        }
        if loadedRoutesUID != selectedDeviceUID {
            loadRoutes()
        } else {
            pushRenderState()
        }
        guard isMonitoring else { return }
        if selectedDevice?.canMonitor != true {
            stopMonitoring()
        } else if selectedDevice != previous {
            restartMonitoring()
        }
    }

    /// A choice from the UI. Monitoring follows the user to the new device.
    func selectDevice(_ uid: String?) {
        selectDevice(uid, persist: true)
    }

    private func selectDevice(_ uid: String?, persist: Bool) {
        let resume = persist && isMonitoring
        stopMonitoring()
        selectedDeviceUID = uid
        if persist {
            UserDefaults.standard.set(uid, forKey: DefaultsKey.audioMonitorDeviceUID)
        }
        loadRoutes()
        if resume, selectedDevice?.canMonitor == true { startMonitoring() }
    }

    // MARK: - Routes

    func isRouted(input: Int, output: Int) -> Bool {
        routes.contains(AudioMonitorRoute(input: input, output: output))
    }

    func setRoute(input: Int, output: Int, enabled: Bool) {
        let route = AudioMonitorRoute(input: input, output: output)
        var next = routes
        if enabled { next.insert(route) } else { next.remove(route) }
        guard next != routes else { return }
        routes = next
        saveRoutes()
        pushRenderState()
    }

    func clearRoutes(input: Int) {
        let next = routes.filter { $0.input != input }
        guard next != routes else { return }
        routes = next
        saveRoutes()
        pushRenderState()
    }

    func setGain(_ value: Double) {
        let clamped = min(max(value, 0), 1)
        guard clamped != gain else { return }
        gain = clamped
        UserDefaults.standard.set(clamped, forKey: DefaultsKey.audioMonitorGain)
        pushRenderState()
    }

    private func loadRoutes() {
        loadedRoutesUID = selectedDeviceUID
        guard let uid = selectedDeviceUID else {
            routes = []
            pushRenderState()
            return
        }
        routes = AudioMonitorSupport.routes(
            for: uid, in: UserDefaults.standard.object(forKey: DefaultsKey.audioMonitorRoutes))
        pushRenderState()
    }

    private func saveRoutes() {
        guard let uid = selectedDeviceUID else { return }
        let defaults = UserDefaults.standard
        defaults.set(AudioMonitorSupport.storing(routes, for: uid,
                                                 in: defaults.object(forKey: DefaultsKey.audioMonitorRoutes)),
                     forKey: DefaultsKey.audioMonitorRoutes)
    }

    // MARK: - Monitoring

    func setMonitoring(_ enabled: Bool) {
        if enabled { requestPermissionAndStart() } else { stopMonitoring() }
    }

    private func requestPermissionAndStart() {
        switch AVCaptureDevice.authorizationStatus(for: .audio) {
        case .authorized:
            microphoneDenied = false
            startMonitoring()
        case .notDetermined:
            Permissions.shared.requestMicrophone { [weak self] granted in
                guard let self else { return }
                self.microphoneDenied = !granted
                if granted { self.startMonitoring() }
            }
        default:
            microphoneDenied = true
        }
    }

    private func restartMonitoring() {
        stopMonitoring()
        startMonitoring()
    }

    private func startMonitoring() {
        guard running == nil else { return }
        guard let device = selectedDevice, device.canMonitor else {
            isMonitoring = false
            return
        }
        pushRenderState()
        let state = render
        var procID: AudioDeviceIOProcID?
        var status = AudioDeviceCreateIOProcIDWithBlock(&procID, device.audioObjectID, nil) {
            _, inputData, _, outputData, _ in
            state.render(input: inputData, output: outputData)
        }
        guard status == noErr, let procID else {
            fail(status)
            return
        }
        status = AudioDeviceStart(device.audioObjectID, procID)
        guard status == noErr else {
            AudioDeviceDestroyIOProcID(device.audioObjectID, procID)
            fail(status)
            return
        }
        running = (device.audioObjectID, procID)
        lastError = nil
        isMonitoring = true
        watchConfiguration(of: device.audioObjectID)
        startLevelTimer()
    }

    private func stopMonitoring() {
        if let running {
            AudioDeviceStop(running.device, running.proc)
            AudioDeviceDestroyIOProcID(running.device, running.proc)
            self.running = nil
        }
        unwatchConfiguration()
        levelTimer?.invalidate()
        levelTimer = nil
        if !inputLevels.isEmpty { inputLevels = [] }
        if isMonitoring { isMonitoring = false }
    }

    private func fail(_ status: OSStatus) {
        lastError = "OSStatus \(status)"
        isMonitoring = false
    }

    private func pushRenderState() {
        guard let device = selectedDevice else {
            render.update(taps: [], inputs: [], gain: 0)
            return
        }
        let taps = AudioMonitorSupport.renderPlan(routes: routes,
                                                  inputLayout: device.inputLayout,
                                                  outputLayout: device.outputLayout)
        let inputs = device.inputs.compactMap {
            AudioMonitorSupport.location(of: $0.index, in: device.inputLayout)
        }
        render.update(taps: taps, inputs: inputs, gain: Float(gain))
    }

    /// A channel-count change rebuilds the layout the render plan points into.
    private func watchConfiguration(of deviceID: AudioObjectID) {
        unwatchConfiguration()
        let block: AudioObjectPropertyListenerBlock = { [weak self] _, _ in
            DispatchQueue.main.async { self?.refreshDevices() }
        }
        var address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreamConfiguration,
                                                 mScope: kAudioObjectPropertyScopeWildcard,
                                                 mElement: kAudioObjectPropertyElementWildcard)
        if AudioObjectAddPropertyListenerBlock(deviceID, &address, halQueue, block) == noErr {
            configurationListener = (deviceID, block)
        }
    }

    private func unwatchConfiguration() {
        guard let listener = configurationListener else { return }
        var address = AudioObjectPropertyAddress(mSelector: kAudioDevicePropertyStreamConfiguration,
                                                 mScope: kAudioObjectPropertyScopeWildcard,
                                                 mElement: kAudioObjectPropertyElementWildcard)
        AudioObjectRemovePropertyListenerBlock(listener.device, &address, halQueue, listener.block)
        configurationListener = nil
    }

    private func startLevelTimer() {
        levelTimer?.invalidate()
        let timer = Timer(timeInterval: 1.0 / 15.0, repeats: true) { [weak self] _ in
            guard let self else { return }
            let peaks = self.render.takePeaks()
            if peaks != self.inputLevels { self.inputLevels = peaks }
        }
        RunLoop.main.add(timer, forMode: .common)
        levelTimer = timer
    }

    // MARK: - HAL reads (halQueue)

    private static func address(_ selector: AudioObjectPropertySelector,
                                scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
                                element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain)
        -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector, mScope: scope, mElement: element)
    }

    private static func readDevices() -> [AudioMonitorDevice] {
        var address = address(kAudioHardwarePropertyDevices)
        var size: UInt32 = 0
        let system = AudioObjectID(kAudioObjectSystemObject)
        guard AudioObjectGetPropertyDataSize(system, &address, 0, nil, &size) == noErr, size > 0 else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(system, &address, 0, nil, &size, &ids) == noErr else { return [] }

        return ids.compactMap { id in
            guard let uid = string(id, kAudioDevicePropertyDeviceUID) else { return nil }
            let inputLayout = layout(id, scope: kAudioObjectPropertyScopeInput)
            let outputLayout = layout(id, scope: kAudioObjectPropertyScopeOutput)
            let inputCount = inputLayout.reduce(0, +)
            let outputCount = outputLayout.reduce(0, +)
            guard inputCount + outputCount > 0 else { return nil }
            return AudioMonitorDevice(
                uid: uid,
                name: string(id, kAudioObjectPropertyName) ?? uid,
                inputs: channels(id, scope: kAudioObjectPropertyScopeInput, count: inputCount),
                outputs: channels(id, scope: kAudioObjectPropertyScopeOutput, count: outputCount),
                inputLayout: inputLayout,
                outputLayout: outputLayout,
                floatStreams: streamsAreFloat(id, scope: kAudioObjectPropertyScopeInput)
                    && streamsAreFloat(id, scope: kAudioObjectPropertyScopeOutput),
                audioObjectID: id)
        }
        .sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
    }

    private static func string(_ id: AudioObjectID,
                               _ selector: AudioObjectPropertySelector,
                               scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal,
                               element: AudioObjectPropertyElement = kAudioObjectPropertyElementMain) -> String? {
        var address = address(selector, scope: scope, element: element)
        guard AudioObjectHasProperty(id, &address) else { return nil }
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, &value) == noErr,
              let value else { return nil }
        return value.takeRetainedValue() as String
    }

    /// Channel count of each buffer the IOProc receives in this direction.
    private static func layout(_ id: AudioObjectID, scope: AudioObjectPropertyScope) -> [Int] {
        var address = address(kAudioDevicePropertyStreamConfiguration, scope: scope)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(id, &address, 0, nil, &size) == noErr, size > 0 else { return [] }
        let raw = UnsafeMutableRawPointer.allocate(byteCount: Int(size),
                                                   alignment: MemoryLayout<AudioBufferList>.alignment)
        defer { raw.deallocate() }
        guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, raw) == noErr else { return [] }
        let list = UnsafeMutableAudioBufferListPointer(raw.assumingMemoryBound(to: AudioBufferList.self))
        return list.map { Int($0.mNumberChannels) }
    }

    private static func channels(_ id: AudioObjectID,
                                 scope: AudioObjectPropertyScope,
                                 count: Int) -> [AudioMonitorChannel] {
        (0..<count).map { index in
            AudioMonitorChannel(index: index,
                                name: string(id, kAudioObjectPropertyElementName,
                                             scope: scope, element: AudioObjectPropertyElement(index + 1)))
        }
    }

    private static func streamsAreFloat(_ id: AudioObjectID, scope: AudioObjectPropertyScope) -> Bool {
        var address = address(kAudioDevicePropertyStreams, scope: scope)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(id, &address, 0, nil, &size) == noErr, size > 0 else { return true }
        var streams = [AudioStreamID](repeating: 0, count: Int(size) / MemoryLayout<AudioStreamID>.size)
        guard AudioObjectGetPropertyData(id, &address, 0, nil, &size, &streams) == noErr else { return true }
        return streams.allSatisfy { stream in
            var formatAddress = Self.address(kAudioStreamPropertyVirtualFormat)
            var format = AudioStreamBasicDescription()
            var formatSize = UInt32(MemoryLayout<AudioStreamBasicDescription>.size)
            guard AudioObjectGetPropertyData(stream, &formatAddress, 0, nil, &formatSize, &format) == noErr else {
                return true
            }
            return format.mFormatID == kAudioFormatLinearPCM
                && format.mFormatFlags & kAudioFormatFlagIsFloat != 0
                && format.mBitsPerChannel == 32
        }
    }
}

/// What the real-time IOProc reads. The main thread replaces it under a lock;
/// the audio thread only ever tries the lock, and plays nothing that cycle
/// if it is taken, so it never waits on the main thread.
private final class AudioMonitorRenderState {
    private static let capacity = 512

    private let lock: UnsafeMutablePointer<os_unfair_lock>
    private let taps: UnsafeMutablePointer<AudioMonitorTap>
    private let inputs: UnsafeMutablePointer<AudioMonitorChannelLocation>
    private let peaks: UnsafeMutablePointer<Float>
    private var tapCount = 0
    private var inputCount = 0
    private var gain: Float = 0

    init() {
        lock = .allocate(capacity: 1)
        lock.initialize(to: os_unfair_lock())
        let empty = AudioMonitorChannelLocation(buffer: 0, offset: 0, stride: 1)
        taps = .allocate(capacity: Self.capacity)
        taps.initialize(repeating: AudioMonitorTap(input: empty, output: empty), count: Self.capacity)
        inputs = .allocate(capacity: Self.capacity)
        inputs.initialize(repeating: empty, count: Self.capacity)
        peaks = .allocate(capacity: Self.capacity)
        peaks.initialize(repeating: 0, count: Self.capacity)
    }

    deinit {
        taps.deallocate()
        inputs.deallocate()
        peaks.deallocate()
        lock.deallocate()
    }

    func update(taps newTaps: [AudioMonitorTap], inputs newInputs: [AudioMonitorChannelLocation], gain newGain: Float) {
        os_unfair_lock_lock(lock)
        tapCount = min(newTaps.count, Self.capacity)
        for index in 0..<tapCount { taps[index] = newTaps[index] }
        inputCount = min(newInputs.count, Self.capacity)
        for index in 0..<inputCount {
            inputs[index] = newInputs[index]
            peaks[index] = 0
        }
        gain = newGain
        os_unfair_lock_unlock(lock)
    }

    /// Audio thread.
    func render(input: UnsafePointer<AudioBufferList>, output: UnsafeMutablePointer<AudioBufferList>) {
        guard os_unfair_lock_trylock(lock) else { return }
        defer { os_unfair_lock_unlock(lock) }
        let inputList = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
        let outputList = UnsafeMutableAudioBufferListPointer(output)
        for index in 0..<inputCount {
            let peak = AudioMonitorSupport.peak(of: inputs[index], in: inputList)
            if peak > peaks[index] { peaks[index] = peak }
        }
        AudioMonitorSupport.mix(taps: taps, count: tapCount, gain: gain,
                                input: inputList, output: outputList)
    }

    /// The loudest sample per input since the last call, then resets.
    func takePeaks() -> [Float] {
        os_unfair_lock_lock(lock)
        defer { os_unfair_lock_unlock(lock) }
        var result = [Float](repeating: 0, count: inputCount)
        for index in 0..<inputCount {
            result[index] = min(peaks[index], 1)
            peaks[index] = 0
        }
        return result
    }
}
