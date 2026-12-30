import Darwin
import Foundation
import IOKit
import StatbarCore

/// Reads the kernel counters. It keeps its two tick buffers and swaps them, so a sample allocates little.
@MainActor
final class SystemSampler {
    // Each mach_host_self() call adds a port reference, so call it once.
    private let host = mach_host_self()
    private let pageSize: UInt64
    private let totalMemory: UInt64
    private var previousTicks: [CPUTicks] = []
    private var currentTicks: [CPUTicks] = []

    init() {
        var size: vm_size_t = 0
        host_page_size(host, &size)
        pageSize = UInt64(size)
        totalMemory = ProcessInfo.processInfo.physicalMemory
    }

    /// Makes the next `cpuUsage()` call measure from now.
    func resetCPUBaseline() {
        _ = readTicks()
    }

    /// The load since the previous call. `nil` on the first call, or when the kernel gives no data.
    func cpuUsage() -> CPUUsage? {
        guard readTicks() else { return nil }
        return CPUUsage(from: previousTicks, to: currentTicks)
    }

    private func readTicks() -> Bool {
        var coreCount: natural_t = 0
        var info: processor_info_array_t?
        var infoCount: mach_msg_type_number_t = 0
        guard host_processor_info(host, PROCESSOR_CPU_LOAD_INFO, &coreCount, &info, &infoCount) == KERN_SUCCESS,
              let info
        else { return false }
        defer {
            let size = vm_size_t(infoCount) * vm_size_t(MemoryLayout<integer_t>.stride)
            vm_deallocate(mach_task_self_, vm_address_t(bitPattern: info), size)
        }

        swap(&previousTicks, &currentTicks)
        currentTicks.removeAll(keepingCapacity: true)
        let states = Int(CPU_STATE_MAX)
        for core in 0..<Int(coreCount) {
            let ticks = info + core * states
            currentTicks.append(CPUTicks(
                user: UInt32(bitPattern: ticks[Int(CPU_STATE_USER)]),
                system: UInt32(bitPattern: ticks[Int(CPU_STATE_SYSTEM)]),
                idle: UInt32(bitPattern: ticks[Int(CPU_STATE_IDLE)]),
                nice: UInt32(bitPattern: ticks[Int(CPU_STATE_NICE)])
            ))
        }
        return true
    }

    func memoryUsage() -> MemoryUsage? {
        var statistics = vm_statistics64_data_t()
        var count = mach_msg_type_number_t(
            MemoryLayout<vm_statistics64_data_t>.stride / MemoryLayout<integer_t>.stride
        )
        let result = withUnsafeMutablePointer(to: &statistics) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) {
                host_statistics64(host, HOST_VM_INFO64, $0, &count)
            }
        }
        guard result == KERN_SUCCESS else { return nil }

        let pages = MemoryPages(
            pageSize: pageSize,
            anonymous: UInt64(statistics.internal_page_count),
            purgeable: UInt64(statistics.purgeable_count),
            wired: UInt64(statistics.wire_count),
            compressor: UInt64(statistics.compressor_page_count),
            fileBacked: UInt64(statistics.external_page_count)
        )
        return MemoryUsage(
            total: totalMemory,
            pages: pages,
            swapUsed: Self.sysctl("vm.swapusage", initial: xsw_usage())?.xsu_used ?? 0,
            pressure: Self.sysctl("kern.memorystatus_vm_pressure_level", initial: Int32(0))
                .flatMap(MemoryPressure.init(kernelLevel:))
        )
    }

    private static func sysctl<Value: BitwiseCopyable>(_ name: String, initial: Value) -> Value? {
        var value = initial
        var size = MemoryLayout<Value>.size
        guard sysctlbyname(name, &value, &size, nil, 0) == 0, size == MemoryLayout<Value>.size else { return nil }
        return value
    }

    /// The kind of each core, from the device tree. The kernel numbers its processors by `logical-cpu-id`.
    static func coreKinds() -> [Int: CoreKind] {
        let cpus = IORegistryEntryFromPath(kIOMainPortDefault, "IODeviceTree:/cpus")
        guard cpus != 0 else { return [:] }
        defer { IOObjectRelease(cpus) }
        var children: io_iterator_t = 0
        guard IORegistryEntryGetChildIterator(cpus, "IODeviceTree", &children) == KERN_SUCCESS else { return [:] }
        defer { IOObjectRelease(children) }

        var kinds: [Int: CoreKind] = [:]
        while case let core = IOIteratorNext(children), core != 0 {
            defer { IOObjectRelease(core) }
            func property(_ key: String) -> Any? {
                IORegistryEntryCreateCFProperty(core, key as CFString, nil, 0)?.takeRetainedValue()
            }
            guard let index = property("logical-cpu-id") as? Int, let type = property("cluster-type") as? Data else {
                continue
            }
            switch type.first {
            case UInt8(ascii: "E"): kinds[index] = .efficiency
            case UInt8(ascii: "P"): kinds[index] = .performance
            default: break
            }
        }
        return kinds
    }
}
