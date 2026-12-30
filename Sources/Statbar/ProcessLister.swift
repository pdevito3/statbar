import Foundation
import StatbarCore

/// Runs `ps`. It is setuid root, so it sees every process. `proc_pid_rusage` sees only those of this user.
enum ProcessLister {
    /// `nil` when `ps` does not run or gives nothing that can be read.
    @concurrent
    static func top(limit: Int) async -> TopProcesses? {
        autoreleasepool {
            guard let output = run() else { return nil }
            let samples = ProcessSample.parse(psOutput: output)
            return samples.isEmpty ? nil : TopProcesses(samples, limit: limit)
        }
    }

    private static func run() -> String? {
        let process = Process()
        let pipe = Pipe()
        process.executableURL = URL(filePath: "/bin/ps")
        process.arguments = ["-Aceo", "pid=,pcpu=,rss=,comm="]
        // A fixed locale keeps the decimal point and lets names in other scripts through.
        process.environment = ["LC_ALL": "en_US.UTF-8"]
        process.standardOutput = pipe
        process.standardError = FileHandle.nullDevice
        guard (try? process.run()) != nil else { return nil }
        let data = try? pipe.fileHandleForReading.readToEnd()
        process.waitUntilExit()
        guard process.terminationStatus == 0, let data else { return nil }
        return String(decoding: data, as: UTF8.self)
    }
}
