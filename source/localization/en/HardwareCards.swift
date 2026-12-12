import SwiftUI
import Darwin
import IOKit

final class HardwareInfo: ObservableObject {
    @Published var temperature: Double?
    @Published var power: Double?
    @Published var clock: Double?
    @Published var utilization: Double?
    @Published var free = 0.0
    @Published var total = 0.0
    @Published var network = "Detecting"
    @Published var history: [Double] = []
    /// CPU temperature + package power with timestamps, for the top chart's temperature line and dashed power line.
    /// `history` above is the GPU temperature only; on Intel machines the AMD sensor history is always empty.
    @Published var cpuSamples: [RogModel.Sample] = []
    private var cpuSampleID = 0
    @Published var cpuTemperature: Double?
    @Published var cpuPower: Double?
    @Published var cpuClock: Double?
    @Published var rxRate: Double?
    @Published var txRate: Double?
    @Published var rxHistory: [Double] = []
    @Published var txHistory: [Double] = []
    private var previousNetwork: (rx: UInt64, tx: UInt64, time: Date)?
    private var timer: Timer?
    init() { update(); timer = Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.update() } }
    deinit { timer?.invalidate() }
    func number(_ name: String) -> Double? {
        var size = 0
        guard sysctlbyname(name,nil,&size,nil,0) == 0 else { return nil }
        if size == 4 { var v: Int32 = 0; guard sysctlbyname(name,&v,&size,nil,0) == 0 else {return nil}; return Double(v) }
        if size == 8 { var v: Int64 = 0; guard sysctlbyname(name,&v,&size,nil,0) == 0 else {return nil}; return Double(v) }
        return nil
    }
    func intelSensors() -> [String: Double] {
        var length = 0
        guard sysctlbyname("debug.intelpower.sensors", nil, &length, nil, 0) == 0, length > 0, length < 65536 else { return [:] }
        var bytes = [CChar](repeating: 0, count: length + 1)
        guard bytes.withUnsafeMutableBufferPointer({ sysctlbyname("debug.intelpower.sensors", $0.baseAddress, &length, nil, 0) }) == 0 else { return [:] }
        let text = String(cString: bytes)
        var values: [String: Double] = [:]
        for token in text.split(whereSeparator: { $0.isWhitespace }) {
            let pair = token.split(separator: "=", maxSplits: 1)
            guard pair.count == 2, let raw = Double(pair[1]) else { continue }
            switch pair[0] {
            case "tctl": values["temperature"] = raw / 1000
            case "pkg_mw": values["power"] = raw / 1000
            default: break
            }
        }
        return values
    }
    func cpuFrequency() -> Double? {
        var size = MemoryLayout<UInt64>.size
        var value: UInt64 = 0
        guard sysctlbyname("hw.cpufrequency", &value, &size, nil, 0) == 0, value > 0 else { return nil }
        return Double(value) / 1_000_000
    }
    func networkCounters() -> (UInt64, UInt64) {
        var list: UnsafeMutablePointer<ifaddrs>?
        guard getifaddrs(&list) == 0, let list else { return (0, 0) }
        defer { freeifaddrs(list) }
        var rx: UInt64 = 0, tx: UInt64 = 0
        var item: UnsafeMutablePointer<ifaddrs>? = list
        while let current = item {
            defer { item = current.pointee.ifa_next }
            guard let addr = current.pointee.ifa_addr, addr.pointee.sa_family == UInt8(AF_LINK),
                  current.pointee.ifa_flags & UInt32(IFF_LOOPBACK) == 0,
                  let data = current.pointee.ifa_data?.assumingMemoryBound(to: if_data.self).pointee else { continue }
            rx += UInt64(data.ifi_ibytes); tx += UInt64(data.ifi_obytes)
        }
        return (rx, tx)
    }
    func update() {
        let cpu = intelSensors()
        cpuTemperature = cpu["temperature"].flatMap { $0 > 0 && $0 < 125 ? $0 : nil }
        cpuPower = cpu["power"].flatMap { $0 > 0 ? $0 : nil }
        cpuClock = cpuFrequency()
        let counters = networkCounters(), now = Date()
        // Two live readings are needed before a line can be drawn. The seeded model history covers preview/screenshots.
        if let t = cpuTemperature {
            cpuSampleID += 1
            cpuSamples.append(RogModel.Sample(id: cpuSampleID, date: now, temp: t, watts: cpuPower))
            if cpuSamples.count > 180 { cpuSamples.removeFirst(cpuSamples.count - 180) }
        }
        if let previousNetwork {
            let elapsed = max(0.25, now.timeIntervalSince(previousNetwork.time))
            rxRate = Double(counters.0 >= previousNetwork.rx ? counters.0-previousNetwork.rx : 0) / elapsed
            txRate = Double(counters.1 >= previousNetwork.tx ? counters.1-previousNetwork.tx : 0) / elapsed
            rxHistory.append(rxRate ?? 0); txHistory.append(txRate ?? 0)
            if rxHistory.count > 40 { rxHistory.removeFirst(); txHistory.removeFirst() }
        }
        previousNetwork = (counters.0, counters.1, now)
        utilization = number("kern.nvgutil").flatMap { (0...10000).contains($0) ? $0 / 100 : nil }
        temperature = number("kern.nvgputemp").flatMap { $0 > 0 && $0 < 125 ? $0 : nil }
        power = number("kern.nvgpupower").flatMap { $0 > 0 ? $0/1000 : nil }
        clock = number("kern.nvgpugfxclk").flatMap { $0 > 0 ? $0 : nil }
        if let temperature { history.append(temperature); if history.count > 60 { history.removeFirst() } }
        if let values = try? FileManager.default.attributesOfFileSystem(forPath: "/") {
            total = (values[.systemSize] as? NSNumber)?.doubleValue ?? 0
            free = (values[.systemFreeSize] as? NSNumber)?.doubleValue ?? 0
        }
        var interfaces: UnsafeMutablePointer<ifaddrs>?
        if getifaddrs(&interfaces) == 0 {
            defer { freeifaddrs(interfaces) }
            var names = Set<String>(); var cursor = interfaces
            while let item = cursor {
                defer { cursor = item.pointee.ifa_next }
                let name = String(cString:item.pointee.ifa_name)
                if name.hasPrefix("en"), item.pointee.ifa_flags & UInt32(IFF_UP) != 0, item.pointee.ifa_addr?.pointee.sa_family == UInt8(AF_INET) { names.insert(name) }
            }
            network = names.isEmpty ? "No IPv4 network connected" : names.sorted().joined(separator: " · ") + " connected"
        }
    }
}
struct HardwareGpuCard: View {
    @ObservedObject var m: RogModel
    @StateObject private var hw = HardwareInfo()
    var body: some View {
        Card(pad: 12, stretch: true) {
            HStack(spacing: 16) {
                Gauge(value: hw.temperature ?? 0, maximum: 100, text: hw.temperature.map { String(format:"%.0f",$0) } ?? "–", unit:"°C", caption:"GPU", size:82)
                Gauge(value: hw.power ?? 0, maximum: 100, text: hw.power.map { String(format:"%.0f",$0) } ?? "–", unit:"W", caption:"Power", size:70)
                VStack(alignment:.leading,spacing:7) {
                    HStack { Text("NVIDIA GeForce RTX 3060").font(T.num(12,.semibold)); Spacer(); Text(hw.clock.map { String(format:"%.0f MHz",$0) } ?? "Clock –").font(T.num(11)).foregroundStyle(T.dim) }
                    HStack { Caps("GPU Utilization"); Spacer(); Text(hw.utilization.map { String(format:"%.1f%%",$0) } ?? "Unavailable").font(T.num(12)) }
                    Segments(lit: hw.utilization.map { min(20,max(0,Int(($0/5).rounded()))) } ?? 0,total:20,height:6).opacity(hw.utilization == nil ? 0.35 : 1).help("GPU core utilization: kern.nvgutil / 100; fan speed is not used as a substitute when unavailable")
                }.foregroundStyle(T.text)
            }
        }
    }
}
struct HardwareStorageCard: View {
    @StateObject private var hw = HardwareInfo()
    var body: some View {
        Card(pad:10,stretch:true) {
            HStack { Image(systemName:"internaldrive").foregroundStyle(T.red); Caps("Disk · System Volume"); Spacer(); Text(hw.total > 0 ? String(format:"%.0f GB",hw.total/1e9) : "–").font(T.num(11)).foregroundStyle(T.text) }
            Segments(lit:hw.total > 0 ? Int((1-hw.free/hw.total)*20):0,total:20,height:5).padding(.top,6)
            Text(String(format:"%.1f GB available · APFS shared container",hw.free/1e9)).font(.system(size:10)).foregroundStyle(T.dim).padding(.top,5)
        }
    }
}
struct HardwareNetworkCard: View {
    @StateObject private var hw = HardwareInfo()
    func rate(_ bytes: Double?) -> String {
        guard let bytes else { return "–" }
        if bytes >= 1_000_000 { return String(format:"%.1f MB/s",bytes/1_000_000) }
        return String(format:"%.0f KB/s",bytes/1_000)
    }
    func rateChart(_ values: [Double], color: Color, label: String) -> some View {
        Canvas { context, size in
            guard values.count > 1 else { return }
            let maximum = max(values.max() ?? 1, 1000)
            var path = Path()
            for (index, value) in values.enumerated() {
                let point = CGPoint(x:CGFloat(index)/CGFloat(values.count-1)*size.width,y:size.height*(1-min(1,value/maximum)))
                if index == 0 { path.move(to:point) } else { path.addLine(to:point) }
            }
            context.stroke(path,with:.color(color),lineWidth:1.5)
        }.accessibilityLabel(label + "rate trend")
    }
    var body: some View {
        Card(pad:10,stretch:true) {
            HStack { Image(systemName:"network").foregroundStyle(T.red); Caps("Network · Live Traffic"); Spacer(); Text(hw.network).font(.system(size:10)).foregroundStyle(T.dim) }
            HStack(spacing:12) {
                Label("↓ \(rate(hw.rxRate))", systemImage:"arrow.down").foregroundStyle(T.text)
                Label("↑ \(rate(hw.txRate))", systemImage:"arrow.up").foregroundStyle(T.text)
                Spacer(minLength:4)
            }.font(T.num(12)).padding(.top,6)
            HStack(spacing:10) {
                rateChart(hw.rxHistory, color:T.red, label:"Download")
                rateChart(hw.txHistory, color:T.text.opacity(0.65), label:"Upload")
            }.frame(height:20).padding(.top,3)
            Text("Sampled from per-interface byte counters every second; shows – when no interface data").font(.system(size:9)).foregroundStyle(T.dim).padding(.top,2)
        }
    }
}
