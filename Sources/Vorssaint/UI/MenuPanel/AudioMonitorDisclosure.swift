// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

/// Lists every input and output channel of one audio device and lets chosen
/// inputs play straight out of chosen outputs (software direct monitoring).
/// Shown under the device pickers in the Volume mixer card.
struct AudioMonitorDisclosure: View {
    @ObservedObject private var l10n = L10n.shared
    @ObservedObject private var monitor = AudioMonitorService.shared
    @State private var expanded = false

    private var s: AudioMonitorStrings { FeatureStrings.audioMonitor(l10n.language) }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button {
                expanded.toggle()
                if expanded { monitor.start() }
            } label: {
                HStack(spacing: 8) {
                    Image(systemName: monitor.isMonitoring ? "ear.fill" : "ear")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(monitor.isMonitoring ? Color.accentColor : .secondary)
                        .frame(width: 16)
                    Text(s.title)
                        .font(.system(size: 11.5, weight: .medium))
                        .foregroundStyle(.secondary)
                    Spacer(minLength: 0)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.secondary)
                        .frame(width: 12)
                        .rotationEffect(.degrees(expanded ? 90 : 0))
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)

            if expanded {
                content
                    .padding(.leading, 24)
            }
        }
        .onAppear {
            // Monitoring left on from an earlier visit keeps its panel open.
            if monitor.isMonitoring { expanded = true }
        }
    }

    @ViewBuilder
    private var content: some View {
        VStack(alignment: .leading, spacing: 8) {
            if monitor.devices.isEmpty {
                message(s.noDevices, systemImage: "speaker.slash")
            } else {
                devicePicker
                if let device = monitor.selectedDevice {
                    monitorControls(device)
                    channelLists(device)
                }
            }
        }
    }

    // MARK: - Device

    private var devicePicker: some View {
        HStack(spacing: 8) {
            Text(s.device)
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
            Spacer(minLength: 6)
            Picker(s.device, selection: deviceBinding) {
                ForEach(monitor.devices) { device in
                    Text("\(device.name) (\(String(format: s.channelCountFormat, device.inputs.count, device.outputs.count)))")
                        .tag(Optional(device.uid))
                }
            }
            .labelsHidden()
            .pickerStyle(.menu)
            .controlSize(.small)
            .frame(maxWidth: 200)
        }
    }

    private var deviceBinding: Binding<String?> {
        Binding(get: { monitor.selectedDeviceUID },
                set: { monitor.selectDevice($0) })
    }

    // MARK: - Monitoring

    @ViewBuilder
    private func monitorControls(_ device: AudioMonitorDevice) -> some View {
        if device.inputs.isEmpty {
            message(s.noInputs, systemImage: "mic.slash")
        } else if device.outputs.isEmpty {
            message(s.noOutputs, systemImage: "speaker.slash")
        } else if !device.floatStreams {
            message(s.unsupportedFormat, systemImage: "exclamationmark.triangle")
        } else {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(s.monitor)
                        .font(.system(size: 11, weight: .medium))
                    Spacer(minLength: 6)
                    Toggle(s.monitor, isOn: monitoringBinding)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                }
                Text(s.caption)
                    .font(.system(size: 9.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 8) {
                    Image(systemName: "speaker.wave.1.fill")
                        .font(.system(size: 10, weight: .semibold))
                        .foregroundStyle(.secondary)
                        .frame(width: 16)
                    Slider(value: gainBinding, in: 0...1)
                        .controlSize(.mini)
                        .accessibilityLabel(s.level)
                    Text("\(Int((monitor.gain * 100).rounded()))%")
                        .font(.system(size: 10.5, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                        .frame(width: 36, alignment: .trailing)
                }
                .help(s.level)

                if monitor.microphoneDenied {
                    HStack(spacing: 6) {
                        message(s.microphoneDenied, systemImage: "mic.badge.xmark")
                        Button(s.openSettings) { Permissions.shared.openMicrophoneSettings() }
                            .controlSize(.small)
                    }
                } else if let error = monitor.lastError {
                    message(String(format: s.errorFormat, error), systemImage: "exclamationmark.triangle")
                }
            }
        }
    }

    private var monitoringBinding: Binding<Bool> {
        Binding(get: { monitor.isMonitoring },
                set: { monitor.setMonitoring($0) })
    }

    private var gainBinding: Binding<Double> {
        Binding(get: { monitor.gain },
                set: { monitor.setGain($0) })
    }

    // MARK: - Channels

    @ViewBuilder
    private func channelLists(_ device: AudioMonitorDevice) -> some View {
        if !device.inputs.isEmpty {
            sectionHeader(s.inputs, systemImage: "mic.fill")
            VStack(spacing: 2) {
                ForEach(device.inputs) { channel in
                    inputRow(channel, device: device)
                }
            }
        }
        if !device.outputs.isEmpty {
            sectionHeader(s.outputs, systemImage: "speaker.wave.2.fill")
            VStack(spacing: 2) {
                ForEach(device.outputs) { channel in
                    outputRow(channel)
                }
            }
        }
    }

    private func sectionHeader(_ title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.system(size: 10.5, weight: .semibold))
            .foregroundStyle(.secondary)
            .padding(.top, 2)
    }

    private func inputRow(_ channel: AudioMonitorChannel, device: AudioMonitorDevice) -> some View {
        let level = monitor.inputLevels.indices.contains(channel.index) ? monitor.inputLevels[channel.index] : 0
        return HStack(spacing: 8) {
            Text(AudioMonitorSupport.channelLabel(channel))
                .font(.system(size: 10.5))
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
            if monitor.isMonitoring {
                LevelBar(level: level)
                    .frame(width: 34, height: 4)
            }
            if device.canMonitor {
                Menu {
                    ForEach(device.outputs) { output in
                        Toggle(String(format: s.outputFormat, AudioMonitorSupport.channelLabel(output)),
                               isOn: routeBinding(input: channel.index, output: output.index))
                    }
                    Divider()
                    Button(s.stopSending) { monitor.clearRoutes(input: channel.index) }
                } label: {
                    Text(AudioMonitorSupport.destinationSummary(input: channel.index,
                                                                routes: monitor.routes,
                                                                offLabel: s.off))
                        .font(.system(size: 10.5))
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
                .help(s.sendTo)
                .accessibilityLabel("\(s.sendTo) – \(AudioMonitorSupport.channelLabel(channel))")
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(Color.primary.opacity(0.035)))
    }

    private func outputRow(_ channel: AudioMonitorChannel) -> some View {
        let sources = monitor.routes.filter { $0.output == channel.index }.map { $0.input + 1 }.sorted()
        return HStack(spacing: 8) {
            Text(AudioMonitorSupport.channelLabel(channel))
                .font(.system(size: 10.5))
                .lineLimit(1)
                .truncationMode(.middle)
                .frame(maxWidth: .infinity, alignment: .leading)
            if !sources.isEmpty {
                Text("← " + sources.map(String.init).joined(separator: ", "))
                    .font(.system(size: 10, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(monitor.isMonitoring ? Color.accentColor : .secondary)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 3)
        .background(RoundedRectangle(cornerRadius: 6, style: .continuous)
            .fill(Color.primary.opacity(0.035)))
    }

    private func routeBinding(input: Int, output: Int) -> Binding<Bool> {
        Binding(get: { monitor.isRouted(input: input, output: output) },
                set: { monitor.setRoute(input: input, output: output, enabled: $0) })
    }

    private func message(_ text: String, systemImage: String) -> some View {
        Label(text, systemImage: systemImage)
            .font(.system(size: 9.5))
            .foregroundStyle(.secondary)
            .lineLimit(3)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// A small peak meter on a −60…0 dBFS scale.
private struct LevelBar: View {
    let level: Float

    private var fraction: CGFloat {
        guard level > 0 else { return 0 }
        let decibels = 20 * log10(level)
        return CGFloat(min(max((decibels + 60) / 60, 0), 1))
    }

    var body: some View {
        GeometryReader { proxy in
            ZStack(alignment: .leading) {
                Capsule().fill(Color.primary.opacity(0.1))
                Capsule()
                    .fill(level >= 0.99 ? Color.red : Color.green)
                    .frame(width: proxy.size.width * fraction)
            }
        }
        .accessibilityHidden(true)
    }
}
