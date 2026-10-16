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

    /// Stops the tool and throws `TimedOut` if it runs longer than `timeout`, so a hung `simctl` can't stall a scan or clean.
    @concurrent
    static func run(_ executable: String, _ arguments: [String], timeout: Duration = .seconds(120)) async throws -> Data {
        let process = Process()
        process.executableURL = URL(filePath: executable)
        process.arguments = arguments
        let output = Pipe()
        process.standardOutput = output
        process.standardError = FileHandle.nullDevice
        try process.run()
        let once = Once()
        let seconds = Double(timeout.components.seconds) + Double(timeout.components.attoseconds) / 1e18
        return try await withCheckedThrowingContinuation { continuation in
            // Reading blocks until the tool exits, so it runs on its own thread instead of the cooperative pool.
            DispatchQueue.global(qos: .userInitiated).async {
                let data = output.fileHandleForReading.readDataToEndOfFile()
                process.waitUntilExit()
                once.resume(continuation) {
                    guard process.terminationStatus == 0 else { throw Failure(status: process.terminationStatus) }
                    return data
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

    /// Resumes a continuation only for whichever of the reader and the timer gets there first.
    private final class Once: @unchecked Sendable {
        private let lock = NSLock()
        private var done = false

        func resume(_ continuation: CheckedContinuation<Data, Error>, with body: () throws -> Data) {
            lock.lock()
            guard !done else { lock.unlock(); return }
            done = true
            lock.unlock()
            continuation.resume(with: Result { try body() })
        }
    }
}
