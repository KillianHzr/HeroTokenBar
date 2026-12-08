import Foundation

/// Asks one question to a tool that speaks JSON-RPC, one line at a time, then closes it.
enum JSONRPCProcess {
    enum Failure: Error, CustomStringConvertible {
        case timeout(String)
        case nonZeroExit(Int32, String)
        case missingResponse(String)
        case refused(String)

        var description: String {
            switch self {
            case .timeout(let name): "timeout: \(name)"
            case .nonZeroExit(let code, let name): "exit \(code): \(name)"
            case .missingResponse(let name): "no answer: \(name)"
            case .refused(let message): "refused: \(message)"
            }
        }
    }

    /// The `result` of the answer numbered `responseID`. Logs and notifications may come mixed with it, hence the search
    /// line by line; the output goes through files, so that a full pipe never blocks the tool.
    static func ask(binary: String, arguments: [String], lines: [String], responseID: Int, timeout: TimeInterval = 20) async throws -> Data {
        let folder = FileManager.default.temporaryDirectory, name = URL(fileURLWithPath: binary).lastPathComponent
        let outURL = folder.appendingPathComponent("herotokenbar-\(UUID().uuidString).jsonl")
        let errURL = folder.appendingPathComponent("herotokenbar-\(UUID().uuidString).stderr")
        FileManager.default.createFile(atPath: outURL.path, contents: nil)
        FileManager.default.createFile(atPath: errURL.path, contents: nil)
        defer {
            try? FileManager.default.removeItem(at: outURL)
            try? FileManager.default.removeItem(at: errURL)
        }
        let out = try FileHandle(forWritingTo: outURL), err = try FileHandle(forWritingTo: errURL), input = Pipe()
        let process = Process()
        process.executableURL = URL(fileURLWithPath: binary)
        process.arguments = arguments
        process.qualityOfService = .userInitiated
        // The short PATH of an app hides the version managers a shim needs.
        process.environment = BinaryLocator.augmentedEnvironment(binaryPath: binary)
        process.standardOutput = out
        process.standardError = err
        process.standardInput = input
        defer {
            try? input.fileHandleForWriting.close()
            try? out.close()
            try? err.close()
            if process.isRunning { process.terminate() }
        }
        // A tool that leaves before reading breaks the pipe: an error here, not a signal that kills the app.
        _ = fcntl(input.fileHandleForWriting.fileDescriptor, F_SETNOSIGPIPE, 1)
        try process.run()
        try? input.fileHandleForWriting.write(contentsOf: Data((lines.joined(separator: "\n") + "\n").utf8))

        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if let answer = try result(in: outURL, id: responseID) { return answer }
            if !process.isRunning { break }
            try await Task.sleep(for: .milliseconds(200))
        }
        // The last lines may have come after the last look.
        if let answer = try result(in: outURL, id: responseID) { return answer }

        logErrors(errURL, name: name)
        guard !process.isRunning else {
            process.terminate()
            DispatchQueue.global().asyncAfter(deadline: .now() + 2) {
                if process.isRunning { kill(process.processIdentifier, SIGKILL) }
            }
            throw Failure.timeout(name)
        }
        throw process.terminationStatus == 0 ? Failure.missingResponse(name) : Failure.nonZeroExit(process.terminationStatus, name)
    }

    /// "exit 1" alone never told anyone what went wrong.
    private static func logErrors(_ url: URL, name: String) {
        guard let data = try? Data(contentsOf: url), let text = String(data: data, encoding: .utf8) else { return }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { AppLog.write("\(name) says: \(LimitsError.redacted(trimmed).suffix(300))") }
    }

    private static func result(in url: URL, id: Int) throws -> Data? {
        guard let data = try? Data(contentsOf: url), let text = String(data: data, encoding: .utf8) else { return nil }
        for line in text.split(whereSeparator: \.isNewline) {
            guard let object = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
                  (object["id"] as? NSNumber)?.intValue == id else { continue }
            if let error = object["error"] as? [String: Any] { throw Failure.refused(error["message"] as? String ?? "no reason") }
            guard let result = object["result"] else { continue }
            return JSONSerialization.isValidJSONObject(result) ? try JSONSerialization.data(withJSONObject: result) : nil
        }
        return nil
    }
}
