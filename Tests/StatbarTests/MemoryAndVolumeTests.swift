import StatbarCore
import Testing

struct MemoryUsageTests {
    private func pages(anonymous: UInt64 = 0, purgeable: UInt64 = 0, fileBacked: UInt64 = 0) -> MemoryPages {
        MemoryPages(
            pageSize: 16_384, anonymous: anonymous, purgeable: purgeable,
            wired: 20, compressor: 10, fileBacked: fileBacked
        )
    }

    @Test func splitsMemoryAsActivityMonitorDoes() {
        let usage = MemoryUsage(
            total: 200 * 16_384, pages: pages(anonymous: 75, purgeable: 5, fileBacked: 35),
            swapUsed: 7, pressure: .normal
        )
        #expect(usage.app == 70 * 16_384)
        #expect(usage.wired == 20 * 16_384)
        #expect(usage.compressed == 10 * 16_384)
        #expect(usage.cached == 40 * 16_384)
        #expect(usage.used == 100 * 16_384)
        #expect(usage.free == 60 * 16_384)
        #expect(usage.usedFraction == 0.5)
        #expect(usage.swapUsed == 7)
    }

    @Test func countersThatDisagreeDoNotUnderflow() {
        let usage = MemoryUsage(
            total: 16_384, pages: pages(anonymous: 1, purgeable: 2, fileBacked: 9), swapUsed: 0, pressure: nil
        )
        #expect(usage.app == 0)
        #expect(usage.free == 0)
    }

    @Test(arguments: [(1, MemoryPressure.normal), (2, .warning), (4, .critical)] as [(Int32, MemoryPressure)])
    func readsTheKernelPressureLevel(level: Int32, pressure: MemoryPressure) {
        #expect(MemoryPressure(kernelLevel: level) == pressure)
    }

    @Test func anUnknownPressureLevelIsNotCalledNormal() {
        #expect(MemoryPressure(kernelLevel: 0) == nil)
    }
}

struct VolumeUsageTests {
    @Test func countsPurgeableSpaceAsAvailable() {
        let volume = VolumeUsage(path: "/", name: "Disk", total: 1000, available: 300, importantAvailable: 400)
        #expect(volume.available == 400)
        #expect(volume.used == 600)
        #expect(volume.usedFraction == 0.6)
    }

    @Test func usesThePlainValueWhenTheVolumeHasNoPurgeableCount() {
        let volume = VolumeUsage(path: "/", name: "Share", total: 1000, available: 300, importantAvailable: 0)
        #expect(volume.available == 300)
    }
}
