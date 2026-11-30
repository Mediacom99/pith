import Darwin
import Foundation

/// The process's memory footprint in bytes, as Activity Monitor shows it.
public func footprint() -> Int {
    var info = task_vm_info_data_t()
    var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<integer_t>.size)
    let result = withUnsafeMutablePointer(to: &info) {
        $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
            task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count)
        }
    }
    return result == KERN_SUCCESS ? Int(info.phys_footprint) : 0
}

/// Random numbers that are the same on every run for a seed, so made-up data is too.
public struct SplitMix64: RandomNumberGenerator {
    var state: UInt64
    public init(seed: UInt64) { state = seed }
    public mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }
}

/// Timings of one kind, in milliseconds: the median, 19 times in 20 and the slowest, as `FEATURES.md` §1 states
/// its targets.
public struct Samples {
    public private(set) var values: [Double] = []
    public init() {}

    public mutating func add(_ duration: Duration) {
        let (seconds, attoseconds) = duration.components
        values.append(Double(seconds) * 1_000 + Double(attoseconds) / 1e15)
    }

    public var median: Double { percentile(50) }
    /// 19 times in 20, by nearest rank.
    public var p95: Double { percentile(95) }
    public var slowest: Double { values.max() ?? 0 }

    public func percentile(_ percent: Double) -> Double {
        guard !values.isEmpty else { return 0 }
        let sorted = values.sorted()
        if percent == 50, sorted.count.isMultiple(of: 2) {
            return (sorted[sorted.count / 2 - 1] + sorted[sorted.count / 2]) / 2
        }
        let rank = Int((percent / 100 * Double(sorted.count)).rounded(.up))
        return sorted[max(0, min(sorted.count, rank) - 1)]
    }

    /// "median 1.234 ms, 19 in 20 2.345 ms, slowest 3.456 ms"
    public var summary: String {
        "median \(Self.ms(median)), 19 in 20 \(Self.ms(p95)), slowest \(Self.ms(slowest))"
    }

    public static func ms(_ value: Double) -> String {
        String(format: value < 10 ? "%.3f ms" : "%.1f ms", value)
    }
}
