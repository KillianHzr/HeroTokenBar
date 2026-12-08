import XCTest
@testable import HeroTokenBar

/// Answers for the whole network: no request of a test ever leaves, even with the gate open.
final class FakeNetwork: URLProtocol, @unchecked Sendable {
    nonisolated(unsafe) static var answer: ((URLRequest) throws -> (Int, [String: String], String))?
    nonisolated(unsafe) private(set) static var requests: [URLRequest] = []

    /// A session that only knows this network.
    static func session() -> URLSession {
        let config = URLSessionConfiguration.ephemeral
        config.protocolClasses = [FakeNetwork.self]
        return URLSession(configuration: config)
    }

    /// Opens the gate, in front of this network only.
    static func install(_ answer: @escaping (URLRequest) throws -> (Int, [String: String], String)) {
        self.answer = answer
        requests = []
        URLProtocol.registerClass(FakeNetwork.self)
        AppEnv.allowLiveFetchForTesting = true
    }

    static func remove() {
        AppEnv.allowLiveFetchForTesting = false
        URLProtocol.unregisterClass(FakeNetwork.self)
        answer = nil
        requests = []
    }

    static func body(of request: URLRequest) -> String {
        if let data = request.httpBody { return String(decoding: data, as: UTF8.self) }
        guard let stream = request.httpBodyStream else { return "" }
        stream.open()
        defer { stream.close() }
        var data = Data(), buffer = [UInt8](repeating: 0, count: 1024)
        while stream.hasBytesAvailable {
            let count = stream.read(&buffer, maxLength: buffer.count)
            if count <= 0 { break }
            data.append(contentsOf: buffer[..<count])
        }
        return String(decoding: data, as: UTF8.self)
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() {}

    override func startLoading() {
        Self.requests.append(request)
        do {
            guard let answer = Self.answer else { throw URLError(.notConnectedToInternet) }
            let (status, headers, body) = try answer(request)
            client?.urlProtocol(self, didReceive: HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: "HTTP/1.1", headerFields: headers)!, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(body.utf8))
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }
}

/// A folder of its own, the Keychain counted and empty, the network closed.
class LimitTestCase: XCTestCase {
    private(set) var folder: URL!

    override func setUpWithError() throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("limits-\(UUID().uuidString)", isDirectory: true).standardizedFileURL
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        KeychainReader.copyMatchingForTesting = { _, _ in errSecItemNotFound }
        KeychainReader.resetQueryCountForTesting()
    }

    override func tearDownWithError() throws {
        KeychainReader.copyMatchingForTesting = nil
        FakeNetwork.remove()
        try? FileManager.default.removeItem(at: folder)
    }

    func assertThrows<T>(_ expected: LimitsError, file: StaticString = #filePath, line: UInt = #line, _ body: () async throws -> T) async {
        do {
            _ = try await body()
            XCTFail("expected \(expected)", file: file, line: line)
        } catch {
            XCTAssertEqual(error as? LimitsError, expected, file: file, line: line)
        }
    }
}

func claudeStatus(_ fiveHour: Double, email: String? = nil, organization: String? = nil) -> ClaudeLimitStatus {
    var status = ClaudeLimitStatus()
    status.fiveHour = .init(utilization: fiveHour)
    status.accountEmail = email
    status.accountOrganizationName = organization
    return status
}

/// Scripted answers, the last one repeated, with the prompt flag of every call.
final class ScriptedClaude: ClaudeLimitsProviding, @unchecked Sendable {
    private let lock = NSLock()
    private var results: [Result<ClaudeLimitStatus, LimitsError>]
    private var flags: [Bool] = []
    private var changes = 0
    var promptFlags: [Bool] { lock.withLock { flags } }
    var keyChanges: Int { lock.withLock { changes } }

    init(_ results: Result<ClaudeLimitStatus, LimitsError>...) { self.results = results }

    func fetch(allowKeychainPrompt: Bool) async throws -> ClaudeLimitStatus {
        try lock.withLock {
            flags.append(allowKeychainPrompt)
            return results.count > 1 ? results.removeFirst() : results[0]
        }.get()
    }

    func sessionKeyChanged() { lock.withLock { changes += 1 } }
}
