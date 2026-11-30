// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import CoreAudio
import Foundation

/// One physical channel of a device, numbered from zero across all of the
/// device's streams in that direction (the order CoreAudio hands them to an
/// IOProc).
struct AudioMonitorChannel: Identifiable, Equatable {
    let index: Int
    /// The driver's own name for the channel, when it gives one.
    let name: String?
    var id: Int { index }
}

/// An input channel sent to an output channel of the same device.
struct AudioMonitorRoute: Hashable, Comparable {
    let input: Int
    let output: Int

    static func < (lhs: Self, rhs: Self) -> Bool {
        (lhs.input, lhs.output) < (rhs.input, rhs.output)
    }
}

/// Where one channel lives inside an IOProc's buffer list: which buffer,
/// which interleaved slot, and how many channels share that buffer.
struct AudioMonitorChannelLocation: Equatable {
    let buffer: Int
    let offset: Int
    let stride: Int
}

/// One copy the render callback performs: an input slot added to an output slot.
struct AudioMonitorTap: Equatable {
    let input: AudioMonitorChannelLocation
    let output: AudioMonitorChannelLocation
}

enum AudioMonitorSupport {
    /// Locates a flattened channel index within a stream layout, given as the
    /// channel count of each buffer in IOProc order.
    static func location(of channel: Int, in layout: [Int]) -> AudioMonitorChannelLocation? {
        guard channel >= 0 else { return nil }
        var remaining = channel
        for (buffer, channels) in layout.enumerated() where channels > 0 {
            if remaining < channels {
                return AudioMonitorChannelLocation(buffer: buffer, offset: remaining, stride: channels)
            }
            remaining -= channels
        }
        return nil
    }

    /// The copies a set of routes needs. Routes naming a channel the device
    /// no longer has are dropped instead of failing the whole plan.
    static func renderPlan(routes: Set<AudioMonitorRoute>,
                           inputLayout: [Int],
                           outputLayout: [Int]) -> [AudioMonitorTap] {
        routes.sorted().compactMap { route in
            guard let input = location(of: route.input, in: inputLayout),
                  let output = location(of: route.output, in: outputLayout) else { return nil }
            return AudioMonitorTap(input: input, output: output)
        }
    }

    /// Adds each tap's input into its output, scaled by `gain`. Buffers are
    /// 32-bit float, the format the HAL gives every IOProc. Runs on the
    /// real-time audio thread: no allocation, no locks, no Swift arrays.
    static func mix(taps: UnsafePointer<AudioMonitorTap>,
                    count: Int,
                    gain: Float,
                    input: UnsafeMutableAudioBufferListPointer,
                    output: UnsafeMutableAudioBufferListPointer) {
        guard count > 0, gain > 0 else { return }
        for index in 0..<count {
            let tap = taps[index]
            guard tap.input.buffer < input.count, tap.output.buffer < output.count else { continue }
            let source = input[tap.input.buffer]
            let destination = output[tap.output.buffer]
            guard let sourceData = source.mData, let destinationData = destination.mData else { continue }
            let sourceFrames = Int(source.mDataByteSize) / (MemoryLayout<Float>.size * tap.input.stride)
            let destinationFrames = Int(destination.mDataByteSize) / (MemoryLayout<Float>.size * tap.output.stride)
            let frames = min(sourceFrames, destinationFrames)
            guard frames > 0 else { continue }
            let samples = sourceData.assumingMemoryBound(to: Float.self)
            let targets = destinationData.assumingMemoryBound(to: Float.self)
            var inIndex = tap.input.offset
            var outIndex = tap.output.offset
            for _ in 0..<frames {
                targets[outIndex] += samples[inIndex] * gain
                inIndex += tap.input.stride
                outIndex += tap.output.stride
            }
        }
    }

    /// The loudest absolute sample of one input channel in this cycle.
    static func peak(of location: AudioMonitorChannelLocation,
                     in input: UnsafeMutableAudioBufferListPointer) -> Float {
        guard location.buffer < input.count else { return 0 }
        let buffer = input[location.buffer]
        guard let data = buffer.mData else { return 0 }
        let frames = Int(buffer.mDataByteSize) / (MemoryLayout<Float>.size * location.stride)
        let samples = data.assumingMemoryBound(to: Float.self)
        var peak: Float = 0
        var sampleIndex = location.offset
        for _ in 0..<max(frames, 0) {
            let value = abs(samples[sampleIndex])
            if value > peak { peak = value }
            sampleIndex += location.stride
        }
        return peak
    }

    // MARK: - Persistence

    /// Routes are saved per device UID as "input:output" strings, a shape
    /// UserDefaults stores as a plain property list.
    static func encode(_ routes: Set<AudioMonitorRoute>) -> [String] {
        routes.sorted().map { "\($0.input):\($0.output)" }
    }

    static func decode(_ raw: Any?) -> Set<AudioMonitorRoute> {
        guard let values = raw as? [String] else { return [] }
        return Set(values.compactMap { value in
            let parts = value.split(separator: ":")
            guard parts.count == 2,
                  let input = Int(parts[0]), let output = Int(parts[1]),
                  input >= 0, output >= 0 else { return nil }
            return AudioMonitorRoute(input: input, output: output)
        })
    }

    /// The routes saved for a device, out of the stored per-device map.
    static func routes(for deviceUID: String, in stored: Any?) -> Set<AudioMonitorRoute> {
        guard let map = stored as? [String: Any] else { return [] }
        return decode(map[deviceUID])
    }

    /// The stored map with one device's routes replaced. An empty set removes
    /// the device so unplugged hardware does not accumulate entries.
    static func storing(_ routes: Set<AudioMonitorRoute>,
                        for deviceUID: String,
                        in stored: Any?) -> [String: [String]] {
        var map: [String: [String]] = [:]
        if let existing = stored as? [String: Any] {
            for (key, value) in existing {
                if let strings = value as? [String] { map[key] = strings }
            }
        }
        map[deviceUID] = routes.isEmpty ? nil : encode(routes)
        return map
    }

    // MARK: - Labels

    /// "1 · Mic/Line" when the driver names the channel, otherwise just the
    /// number, so channels always line up with the device's own labels.
    static func channelLabel(_ channel: AudioMonitorChannel) -> String {
        let number = "\(channel.index + 1)"
        guard let name = channel.name?.trimmingCharacters(in: .whitespacesAndNewlines),
              !name.isEmpty, name != number else { return number }
        return "\(number) · \(name)"
    }

    /// The compact summary of where one input is sent: "Off", "1", "1+2".
    static func destinationSummary(input: Int,
                                   routes: Set<AudioMonitorRoute>,
                                   offLabel: String) -> String {
        let outputs = routes.filter { $0.input == input }.map(\.output).sorted()
        guard !outputs.isEmpty else { return offLabel }
        return outputs.map { "\($0 + 1)" }.joined(separator: "+")
    }

    /// The device chosen when nothing is saved, or the saved one is gone: the
    /// current input if it can play back too, then any device with both
    /// directions, then the current input alone.
    static func preferredDeviceUID(savedUID: String?,
                                   devices: [(uid: String, inputs: Int, outputs: Int)],
                                   currentInputUID: String?) -> String? {
        if let savedUID, devices.contains(where: { $0.uid == savedUID }) { return savedUID }
        if let currentInputUID,
           devices.contains(where: { $0.uid == currentInputUID && $0.inputs > 0 && $0.outputs > 0 }) {
            return currentInputUID
        }
        if let duplex = devices.first(where: { $0.inputs > 0 && $0.outputs > 0 }) { return duplex.uid }
        if let currentInputUID, devices.contains(where: { $0.uid == currentInputUID }) { return currentInputUID }
        return devices.first?.uid
    }
}
