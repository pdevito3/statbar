import StatbarCore
import Testing

struct FormattingTests {
    @Test(arguments: [(0, "0%"), (0.074, "7%"), (0.996, "100%"), (1.2, "100%"), (-0.1, "0%"), (Double.nan, "0%")])
    func percent(fraction: Double, text: String) {
        #expect(Format.percent(fraction) == text)
    }

    @Test(arguments: [(0.0, "0.0%"), (97.65, "97.7%"), (412, "412.0%")])
    func processPercent(value: Double, text: String) {
        #expect(Format.processPercent(value) == text)
    }

    @Test(arguments: [
        (0, "0 bytes"), (1023, "1023 bytes"), (1024, "1.0 KB"), (18_575_704_064, "17.3 GB"),
        (34_359_738_368, "32.0 GB"), (536_870_912, "512 MB"), (1_073_741_823, "1.0 GB"),
    ] as [(UInt64, String)])
    func memory(bytes: UInt64, text: String) {
        #expect(Format.memory(bytes) == text)
    }

    @Test(arguments: [
        (999, "999 bytes"), (1000, "1.0 KB"), (99_940_000, "99.9 MB"), (99_960_000, "100 MB"),
        (999_700_000, "1.0 GB"), (363_000_000_000, "363 GB"), (15_000_000_000_000, "15.0 TB"),
    ] as [(UInt64, String)])
    func storage(bytes: UInt64, text: String) {
        #expect(Format.storage(bytes) == text)
    }

    @Test(arguments: [(1, "1 item"), (0, "0 items"), (999, "999 items"), (1000, "1,000 items"), (1_234_567, "1,234,567 items")])
    func count(value: Int, text: String) {
        #expect(Format.count(value, "item", "items") == text)
    }
}
