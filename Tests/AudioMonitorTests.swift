// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import CoreAudio
import Foundation

enum AudioMonitorTests {
    static func run(_ suite: TestSuite) {
        // An interface whose IOProc gets one stereo buffer then one mono buffer.
        let layout = [2, 1]
        suite.expect(AudioMonitorSupport.location(of: 0, in: layout)
            == AudioMonitorChannelLocation(buffer: 0, offset: 0, stride: 2),
            "the first channel is the first slot of the first buffer")
        suite.expect(AudioMonitorSupport.location(of: 1, in: layout)
            == AudioMonitorChannelLocation(buffer: 0, offset: 1, stride: 2),
            "channels inside an interleaved buffer step by its channel count")
        suite.expect(AudioMonitorSupport.location(of: 2, in: layout)
            == AudioMonitorChannelLocation(buffer: 1, offset: 0, stride: 1),
            "channel numbering continues into the next stream")
        suite.expect(AudioMonitorSupport.location(of: 3, in: layout) == nil,
            "a channel past the device's last one has no location")
        suite.expect(AudioMonitorSupport.location(of: 0, in: [0, 2])
            == AudioMonitorChannelLocation(buffer: 1, offset: 0, stride: 2),
            "an empty stream is skipped without shifting the buffer index")

        let routes: Set<AudioMonitorRoute> = [.init(input: 2, output: 1), .init(input: 0, output: 0),
                                              .init(input: 9, output: 0)]
        let plan = AudioMonitorSupport.renderPlan(routes: routes, inputLayout: layout, outputLayout: [2])
        suite.expect(plan.count == 2, "routes to channels the device no longer has are dropped from the plan")

        // Mix: input 0 (stereo L) -> out L, input 2 (mono) -> out R, half gain.
        let frames = 4
        var stereoIn: [Float] = [0.2, 9, 0.4, 9, 0.6, 9, 0.8, 9]
        var monoIn: [Float] = [1, -1, 1, -1]
        var stereoOut: [Float] = [0.1, 0, 0.1, 0, 0.1, 0, 0.1, 0]
        let input = AudioBufferList.allocate(maximumBuffers: 2)
        let output = AudioBufferList.allocate(maximumBuffers: 1)
        defer { free(input.unsafeMutablePointer); free(output.unsafeMutablePointer) }
        stereoIn.withUnsafeMutableBytes { stereo in
            monoIn.withUnsafeMutableBytes { mono in
                stereoOut.withUnsafeMutableBytes { out in
                    input[0] = AudioBuffer(mNumberChannels: 2, mDataByteSize: UInt32(stereo.count), mData: stereo.baseAddress)
                    input[1] = AudioBuffer(mNumberChannels: 1, mDataByteSize: UInt32(mono.count), mData: mono.baseAddress)
                    output[0] = AudioBuffer(mNumberChannels: 2, mDataByteSize: UInt32(out.count), mData: out.baseAddress)
                    plan.withUnsafeBufferPointer { taps in
                        AudioMonitorSupport.mix(taps: taps.baseAddress!, count: taps.count, gain: 0.5,
                                                input: input, output: output)
                    }
                    suite.expect(AudioMonitorSupport.peak(
                        of: AudioMonitorChannelLocation(buffer: 1, offset: 0, stride: 1), in: input) == 1,
                        "the peak meter reads the loudest absolute sample of one channel")
                    suite.expect(AudioMonitorSupport.peak(
                        of: AudioMonitorChannelLocation(buffer: 0, offset: 0, stride: 2), in: input) == 0.8,
                        "the peak meter ignores the other interleaved channel")
                }
            }
        }
        let expected: [Float] = [0.2, 0.5, 0.3, -0.5, 0.4, 0.5, 0.5, -0.5]
        suite.expect(zip(stereoOut, expected).allSatisfy { abs($0 - $1) < 0.0001 } && frames == 4,
            "monitoring adds each routed input into its output at the monitor level, leaving other audio in place")

        // Persistence.
        let encoded = AudioMonitorSupport.encode(routes)
        suite.expect(encoded == ["0:0", "2:1", "9:0"], "routes save as sorted input:output strings")
        suite.expect(AudioMonitorSupport.decode(encoded + ["bad", "-1:2", "3"]) == routes,
            "malformed saved routes are ignored")
        let stored = AudioMonitorSupport.storing(routes, for: "focusrite", in: ["other": ["1:1"]])
        suite.expect(AudioMonitorSupport.routes(for: "focusrite", in: stored) == routes
                     && stored["other"] == ["1:1"],
            "each device keeps its own routes")
        suite.expect(AudioMonitorSupport.storing([], for: "other", in: stored)["other"] == nil,
            "clearing a device's routes removes its entry")

        // Labels.
        suite.expect(AudioMonitorSupport.channelLabel(.init(index: 0, name: "Mic/Line")) == "1 · Mic/Line",
            "a named channel shows its number and the driver's name")
        suite.expect(AudioMonitorSupport.channelLabel(.init(index: 3, name: " ")) == "4",
            "an unnamed channel shows its number")
        suite.expect(AudioMonitorSupport.destinationSummary(input: 0, routes: [.init(input: 0, output: 1),
                                                                               .init(input: 0, output: 0)],
                                                            offLabel: "Off") == "1+2",
            "an input's destinations read as joined output numbers")
        suite.expect(AudioMonitorSupport.destinationSummary(input: 5, routes: routes, offLabel: "Off") == "Off",
            "an input sent nowhere reads as off")

        // Default device.
        let devices: [(uid: String, inputs: Int, outputs: Int)] = [
            ("speakers", 0, 2), ("usb-mic", 1, 0), ("interface", 4, 6),
        ]
        suite.expect(AudioMonitorSupport.preferredDeviceUID(savedUID: "usb-mic", devices: devices,
                                                            currentInputUID: "interface") == "usb-mic",
            "a saved device that is present stays selected")
        suite.expect(AudioMonitorSupport.preferredDeviceUID(savedUID: "gone", devices: devices,
                                                            currentInputUID: "usb-mic") == "interface",
            "without a usable saved device, a device that can monitor is preferred")
        suite.expect(AudioMonitorSupport.preferredDeviceUID(savedUID: nil, devices: [("usb-mic", 1, 0)],
                                                            currentInputUID: "usb-mic") == "usb-mic",
            "with nothing duplex, the current input is shown so its channels are still listed")
    }
}
