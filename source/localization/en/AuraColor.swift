// SPDX-License-Identifier: BSD-3-Clause-Clear
// ROG keyboard Aura (single-colour N-KEY keyboard, USB 0b05:19b6).
//
// AsusWmi's ASUS_SET_AURA only sends a mode with a fixed red colour. The 0.6.x
// builds also talk to the keyboard's vendor HID interface directly (feature
// report 0x5D) so the colour, the effect and the speed can be chosen. This file
// restores that path and keeps the driver-based mode in sync (Fn+F4).
//
// Packet layout (G-Helper / hid-asus convention, padded to 128 bytes):
//   5D B3 00 <mode> <r> <g> <b> <speed> 00 ...
// preceded by the "ASUS Tech.Inc." wake-up reports on 0x5A and 0x5D, and
// followed by MESSAGE_SET (5D B5 ...) and MESSAGE_APPLY (5D B4).

import AppKit
import Foundation
import IOKit
import IOKit.hid
import SwiftUI

final class AuraColor {
    static let shared = AuraColor()

    // name -> value used in the 0x5D effect packet
    static let modes: [(name: String, value: Int)] = [
        ("Static", 0), ("Breathe", 1), ("Cycle", 2), ("Strobe", 10)
    ]
    static let speedBytes: [UInt8] = [0xE1, 0xEB, 0xF5]   // Slow, Normal, Fast

    // The nine swatches of the 0.6.3 "Colour" row, sampled from its UI.
    // Values are 0...1 from the exact RGB the 0.6.3 build sends to the keyboard.
    static let swatches: [(name: String, r: Double, g: Double, b: Double)] = [
        ("Red", 235/255, 76/255, 42/255), ("Orange", 240/255, 146/255, 56/255),
        ("Yellow", 251/255, 230/255, 81/255), ("Green", 125/255, 251/255, 104/255),
        ("Cyan", 101/255, 214/255, 251/255), ("Blue", 52/255, 88/255, 246/255),
        ("Purple", 154/255, 70/255, 246/255), ("White", 1.00, 1.00, 1.00),
        ("Deep red", 235/255, 76/255, 42/255)
    ]

    private let queue = DispatchQueue(label: "com.rogcontrol.auracolor", qos: .userInteractive)
    private let lock = NSLock()
    private var manager: IOHIDManager?
    private var pending: (mode: Int, r: Int, g: Int, b: Int, speed: Int)?
    private var draining = false
    private var greeted = false

    var available: Bool { !devices(withReport: 0x5D).isEmpty }

    // MARK: - HID transport

    private func openManager() -> IOHIDManager? {
        if let manager { return manager }
        let m = IOHIDManagerCreate(kCFAllocatorDefault, IOOptionBits(kIOHIDOptionsTypeNone))
        let matching: CFDictionary = [
            kIOHIDVendorIDKey as String: NSNumber(value: 0x0B05),
            kIOHIDProductIDKey as String: NSNumber(value: 0x19B6)
        ] as CFDictionary
        IOHIDManagerSetDeviceMatching(m, matching)
        // A refused IOHIDManagerOpen (Input Monitoring not granted to this
        // build) does not stop IOHIDManagerCopyDevices or IOHIDDeviceOpen, and
        // the keyboard's vendor interfaces answer feature reports either way.
        // Treating that code as fatal was the second reason no colour arrived.
        _ = IOHIDManagerOpen(m, IOOptionBits(kIOHIDOptionsTypeNone))
        manager = m
        return m
    }

    // The 0x5D packet is 17 bytes, so any interface with room for it will do.
    // N-KEY boards on this platform expose 61- and 64-byte feature reports;
    // requiring 93 (== 0x5D) bytes used to hide every interface and the colour
    // was never sent at all, which left only the driver's fixed red.
    private func devices(withReport reportID: UInt8) -> [IOHIDDevice] {
        guard let m = openManager(), let set = IOHIDManagerCopyDevices(m) as? Set<IOHIDDevice> else { return [] }
        let need = max(17, Int(reportID) >> 1)                      // 17 bytes, i.e. the packet itself
        return set.filter { d in
            guard let max = IOHIDDeviceGetProperty(d, kIOHIDMaxFeatureReportSizeKey as CFString) as? NSNumber else { return false }
            guard max.intValue >= need else { return false }
            return IOHIDDeviceOpen(d, IOOptionBits(kIOHIDOptionsTypeNone)) == kIOReturnSuccess
        }
    }

    private func send(_ bytes: [UInt8], to device: IOHIDDevice, type: IOHIDReportType) -> IOReturn {
        // Pad to what the interface actually accepts (61/64 bytes here); a
        // 128-byte buffer is rejected by IOHIDDeviceSetReport on these boards.
        let cap = IOHIDDeviceGetProperty(device, kIOHIDMaxFeatureReportSizeKey as CFString) as? NSNumber
        let limit = min(max(cap?.intValue ?? 64, 17), 128)
        var packet = bytes
        if packet.count < limit { packet.append(contentsOf: [UInt8](repeating: 0, count: limit - packet.count)) }
        if packet.count > limit { packet = Array(packet[0..<limit]) }
        let id = CFIndex(packet[0])
        return packet.withUnsafeBytes { raw -> IOReturn in
            guard let base = raw.baseAddress else { return kIOReturnBadArgument }
            return IOHIDDeviceSetReport(device, type, id, base.assumingMemoryBound(to: UInt8.self), packet.count)
        }
    }

    // The keyboard needs a wake-up/enable sequence once per launch.
    private func greet(_ devices: [IOHIDDevice]) {
        guard !greeted else { return }
        greeted = true
        let magic: [UInt8] = Array("ASUS Tech.Inc.".utf8)             // 14 bytes
        for d in devices {
            _ = send([0x5A] + magic, to: d, type: kIOHIDReportTypeFeature)
            _ = send([0x5D] + magic, to: d, type: kIOHIDReportTypeFeature)
        }
    }

    // MARK: - Sending a light setting

    /// Queues a full Aura setting. All writes happen on a serial queue so the
    /// keyboard never sees interleaved packets from rapid slider/color changes.
    func setLight(mode: Int, r: Int, g: Int, b: Int, speed: Int) {
        lock.lock()
        pending = (mode, max(0, min(255, r)), max(0, min(255, g)), max(0, min(255, b)), max(0, min(2, speed)))
        let shouldDrain = !draining
        if shouldDrain { draining = true }
        lock.unlock()
        guard shouldDrain else { return }

        queue.async { [weak self] in
            guard let self else { return }
            while true {
                self.lock.lock()
                let job = self.pending
                self.pending = nil
                self.lock.unlock()
                guard let job else {
                    self.lock.lock(); self.draining = false; self.lock.unlock()
                    return
                }
                self.write(job)
            }
        }
    }

    private func write(_ job: (mode: Int, r: Int, g: Int, b: Int, speed: Int)) {
        let targets = devices(withReport: 0x5D)
        guard !targets.isEmpty else { return }
        greet(targets)

        let modeValue = job.mode >= 0 && job.mode < Self.modes.count ? Self.modes[job.mode].value : 0
        let speedByte = Self.speedBytes[job.speed]
        var message = [UInt8](repeating: 0, count: 17)
        message[0] = 0x5D
        message[1] = 0xB3
        message[3] = UInt8(truncatingIfNeeded: modeValue)
        message[4] = UInt8(truncatingIfNeeded: job.r)
        message[5] = UInt8(truncatingIfNeeded: job.g)
        message[6] = UInt8(truncatingIfNeeded: job.b)
        message[7] = speedByte

        for d in targets {
            _ = send(message, to: d, type: kIOHIDReportTypeFeature)
            _ = send([0x5D, 0xB5, 0x00, 0x00, 0x00], to: d, type: kIOHIDReportTypeFeature)
            _ = send([0x5D, 0xB4], to: d, type: kIOHIDReportTypeFeature)
        }
    }
}

// MARK: - Model glue

extension RogModel {
    var auraRgbAvailable: Bool { AuraColor.shared.available }

    /// The driver only knows three modes (static, breathe, strobe). Cycle is
    /// sent over HID; for the driver we mirror it onto breathe so Fn+F4 keeps
    /// stepping through compatible states.
    func auraDriverMode(_ uiMode: Int) -> Int {
        switch uiMode {
        case 0: return 0                         // Static
        case 1, 2: return 1                      // Breathe / Cycle
        case 3: return 2                         // Strobe
        default: return 0
        }
    }

    func auraRGB() -> (r: Int, g: Int, b: Int) {
        let ns = NSColor(cgColor: auraColor.cgColor ?? NSColor.white.cgColor)?.usingColorSpace(.sRGB)
            ?? NSColor(red: 1, green: 1, blue: 1, alpha: 1)
        var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, a: CGFloat = 0
        ns.getRed(&r, green: &g, blue: &b, alpha: &a)
        return (Int((r * 255).rounded()), Int((g * 255).rounded()), Int((b * 255).rounded()))
    }

    func sendAuraColor() {
        guard AuraColor.shared.available else {
            lightingError = "Aura colour needs Input Monitoring access for RogControl. Allow it in System Settings, then reopen the app."
            message = lightingError
            return
        }
        let rgb = auraRGB()
        AuraColor.shared.setLight(mode: auraMode, r: rgb.r, g: rgb.g, b: rgb.b, speed: auraSpeed)
        lightingError = ""
        message = "Aura \(AuraColor.modes[min(auraMode, AuraColor.modes.count - 1)].name), \(AuraColor.speedBytes[min(auraSpeed, 2)].hexa)"
    }

    func setAuraMode(_ index: Int) {
        auraMode = max(0, min(index, AuraColor.modes.count - 1))
        UserDefaults.standard.set(auraMode, forKey: "aura.mode")
        let driver = auraDriverMode(auraMode)
        if st.hasAura { _ = Asus.set(.aura, driver); st = Asus.state() }
        if auraColorOn { sendAuraColor() }
    }

    func setAuraColor(_ color: Color) {
        auraColor = color
        auraColorOn = true
        UserDefaults.standard.set(true, forKey: "aura.color.on")
        if let data = try? NSKeyedArchiver.archivedData(withRootObject: NSColor(cgColor: color.cgColor ?? NSColor.white.cgColor) ?? NSColor.white, requiringSecureCoding: false) {
            UserDefaults.standard.set(data, forKey: "aura.color")
        }
        sendAuraColor()
    }

    func setAuraSpeed(_ index: Int) {
        auraSpeed = max(0, min(index, AuraColor.speedBytes.count - 1))
        UserDefaults.standard.set(auraSpeed, forKey: "aura.speed")
        if auraColorOn { sendAuraColor() }
    }

    func enableAuraColor(_ on: Bool) {
        auraColorOn = on
        UserDefaults.standard.set(on, forKey: "aura.color.on")
        if on { sendAuraColor() } else { message = "Aura colour off" }
    }
}

private extension UInt8 {
    var hexa: String { String(format: "%02X", self) }
}
