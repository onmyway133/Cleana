import Foundation

/// Runs a command line tool and returns its standard output.
nonisolated enum Shell {
    struct Failure: Error {
        let status: Int32
    }

    struct TimedOut: LocalizedError {
        let executable: String
        var errorDescription: String? { "\(URL(filePath: executable).lastPathComponent) didn't finish in time" }
    }

    /// What a finished tool printed and its exit status.
    struct Output: Sendable {
        let status: Int32
        let data: Data

        var text: String { String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines) }
        var lines: [String] { text.split(separator: "\n").map(String.init) }
    }

    /// Stops the tool and throws `TimedOut` if it runs longer than `timeout`, so a hung `simctl` can't stall a scan or clean.
    /// Throws `Failure` when the tool exits with a non-zero status.
    @concurrent
    static func run(
        _ executable: String, _ arguments: [String],
        environment: [String: String] = [:], directory: URL? = nil, timeout: Duration = .seconds(120)
    ) async throws -> Data {
        let output = try await execute(executable, arguments, environment: environment, directory: directory, timeout: timeout)
        guard output.status == 0 else { throw Failure(status: output.status) }
        return output.data
    }

    /// Like `run`, but returns the exit status instead of throwing for it, for tools like `git merge-base --is-ancestor`
    /// that answer with it. `environment` is added to Cleana's own.
    @concurrent
    static func execute(
        _ executable: String, _ arguments: [String],
        environment: [String: String] = [:], directory: URL? = nil, timeout: Duration = .seconds(120)
    ) async throws -> Output {
        let process = Process()
        process.executableURL = URL(filePath: executable)
        process.arguments = arguments
        if !environment.isEmpty {
            process.environment = ProcessInfo.processInfo.environment.merging(environment) { $1 }
        }
        if let directory {
            process.currentDirectoryURL = directory
        }
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        process.standardInput = FileHandle.nullDevice
        // Finished when both the output is read to its end and the tool has exited. `waitUntilExit()` on a
        // GCD thread sometimes kept waiting long after the tool exited, so the exit comes from `terminationHandler`.
        let finished = DispatchGroup()
        finished.enter()
        finished.enter()
        process.terminationHandler = { _ in finished.leave() }
        try process.run()
        let once = Once()
        let seconds = Double(timeout.components.seconds) + Double(timeout.components.attoseconds) / 1e18
        return try await withCheckedThrowingContinuation { continuation in
            // Reading blocks until the tool closes its output, so it runs on its own thread instead of the cooperative pool.
            let data = DataBox()
            DispatchQueue.global(qos: .userInitiated).async {
                data.value = output.fileHandleForReading.readDataToEndOfFile()
                finished.leave()
            }
            finished.notify(queue: .global(qos: .userInitiated)) {
                once.resume(continuation) {
                    Output(status: process.terminationStatus, data: data.value)
                }
            }
            DispatchQueue.global().asyncAfter(deadline: .now() + seconds) {
                once.resume(continuation) {
                    process.terminate()
                    throw TimedOut(executable: executable)
                }
            }
        }
    }

    /// The output, written by the reading thread before the group it leaves lets anything read it.
    private final class DataBox: @unchecked Sendable {
        var value = Data()
    }

    /// Resumes a continuation only for whichever of the reader and the timer gets there first.
    private final class Once: @unchecked Sendable {
        private let lock = NSLock()
        private var done = false

        func resume(_ continuation: CheckedContinuation<Output, Error>, with body: () throws -> Output) {
            lock.lock()
            guard !done else { lock.unlock(); return }
            done = true
            lock.unlock()
            continuation.resume(with: Result { try body() })
        }
    }
}
