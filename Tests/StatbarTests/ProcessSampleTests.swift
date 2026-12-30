@testable import Statbar
import StatbarCore
import Testing

struct ProcessSampleTests {
    @Test func readsNamesWithSpaces() {
        let samples = ProcessSample.parse(psOutput: """
              1   0.5  12288 launchd
          61808 197.7 169904 Google Chrome Helper (Renderer)

        """)
        #expect(samples == [
            ProcessSample(id: 1, name: "launchd", cpuPercent: 0.5, memory: 12_582_912),
            ProcessSample(id: 61808, name: "Google Chrome Helper (Renderer)", cpuPercent: 197.7, memory: 173_981_696),
        ])
    }

    @Test(arguments: [
        "", "   ", "PID %CPU RSS COMM", "12 0.1 300", "12 0.1 300   ", "-4 0.1 300 name",
        "12 nan 300 name", "12 -1 300 name", "12 0.1 -300 name", "12 0.1 18446744073709551615 name", "12 0,1 300 name",
    ])
    func skipsAMalformedLine(line: String) {
        let samples = ProcessSample.parse(psOutput: line + "\n  7 1.0 1 good\n")
        #expect(samples.map(\.name) == ["good"])
    }

    @Test func listsTheLargestFirst() {
        let samples = [
            ProcessSample(id: 3, name: "a", cpuPercent: 1, memory: 30),
            ProcessSample(id: 2, name: "b", cpuPercent: 9, memory: 10),
            ProcessSample(id: 1, name: "c", cpuPercent: 1, memory: 20),
        ]
        let top = TopProcesses(samples, limit: 2)
        #expect(top.byCPU.map(\.id) == [2, 1])
        #expect(top.byMemory.map(\.id) == [3, 1])
    }

    @Test func listsTheProcessesOfThisMac() async throws {
        let top = try #require(await ProcessLister.top(limit: 5)).byMemory
        #expect(top.count == 5)
        #expect(top[0].memory >= top[4].memory)
        #expect(top[4].memory > 0)
    }
}
