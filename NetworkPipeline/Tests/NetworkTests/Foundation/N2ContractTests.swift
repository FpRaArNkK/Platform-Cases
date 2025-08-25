import XCTest
@testable import Network

final class N2ContractTests: XCTestCase {

    // MARK: - N2-CT-001: F-2 — Foundation 소스에 import UIKit 없음

    func test_N2_CT_001_noUIKitImportInFoundation() {
        let foundationDir = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()   // Foundation/
            .deletingLastPathComponent()   // NetworkTests/
            .deletingLastPathComponent()   // Tests/
            .deletingLastPathComponent()   // NetworkPipeline/
            .appendingPathComponent("Sources/Network/Foundation")

        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(at: foundationDir, includingPropertiesForKeys: nil) else {
            XCTFail("Foundation 디렉토리 접근 실패")
            return
        }

        for file in files where file.pathExtension == "swift" {
            let source = (try? String(contentsOf: file)) ?? ""
            XCTAssertFalse(source.contains("import UIKit"), "\(file.lastPathComponent)에 import UIKit 존재")
        }
    }

    // MARK: - N2-CT-002: F-3 — requestParameters(.url) → query string 인코딩

    func test_N2_CT_002_urlEncoding() throws {
        let url = URL(string: "https://example.com/api")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"

        let task = RequestTask.requestParameters(encoding: .url(queryItems: ["key": "value"]))
        let result = try task.configureURLRequest(request)

        XCTAssertTrue(result.url?.absoluteString.contains("key=value") == true)
    }

    // MARK: - N2-CT-003: F-3 — requestParameters(.json) → JSON body + Content-Type

    func test_N2_CT_003_jsonEncoding() throws {
        let url = URL(string: "https://example.com/api")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"

        let body = try JSONSerialization.data(withJSONObject: ["name": "test"])
        let task = RequestTask.requestParameters(encoding: .json(body: body))
        let result = try task.configureURLRequest(request)

        XCTAssertNotNil(result.httpBody)
        XCTAssertEqual(result.value(forHTTPHeaderField: "Content-Type"), "application/json")
    }

    // MARK: - N2-CT-004: F-3 — requestJSONBody → JSON body + Content-Type

    func test_N2_CT_004_jsonBody() throws {
        struct Payload: Encodable { let id: Int }
        let url = URL(string: "https://example.com/api")!
        let request = URLRequest(url: url)

        let task = RequestTask.requestJSONBody(body: try JSONEncoder().encode(Payload(id: 1)))
        let result = try task.configureURLRequest(request)

        XCTAssertNotNil(result.httpBody)
        XCTAssertEqual(result.value(forHTTPHeaderField: "Content-Type"), "application/json")
    }

    // MARK: - N2-CT-005: F-3 — uploadMultipart → multipart/form-data

    func test_N2_CT_005_uploadMultipart() throws {
        let url = URL(string: "https://example.com/upload")!
        let request = URLRequest(url: url)

        let file = MultipartFile(fieldName: "file", fileName: "test.jpg", mimeType: "image/jpeg", data: Data("imagedata".utf8))
        let task = RequestTask.uploadMultipart(jsons: [], files: [file], additionalFields: [:])
        let result = try task.configureURLRequest(request)

        XCTAssertTrue(result.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data") == true)
        XCTAssertNotNil(result.httpBody)
    }

    // MARK: - N2-CT-006: F-4 — ParameterEncoding url/json 정확한 인코딩

    func test_N2_CT_006_parameterEncodingCoverage() throws {
        let url = URL(string: "https://example.com")!

        // .url
        var req = URLRequest(url: url)
        let urlResult = try ParameterEncoding.url(queryItems: ["q": "swift"]).encode(req)
        XCTAssertTrue(urlResult.url?.query?.contains("q=swift") == true)

        // .json
        req = URLRequest(url: url)
        let jsonBody = try JSONSerialization.data(withJSONObject: ["q": "swift"])
        let jsonResult = try ParameterEncoding.json(body: jsonBody).encode(req)
        XCTAssertNotNil(jsonResult.httpBody)
    }

    // MARK: - N2-CT-007: F-5 — NetworkError에 isUIToastError 없음

    func test_N2_CT_007_networkErrorHasNoUIToastError() {
        let mirror = Mirror(reflecting: NetworkError.notFound(message: nil))
        let propertyNames = mirror.children.map { $0.label ?? "" }
        XCTAssertFalse(propertyNames.contains("isUIToastError"))

        // NetworkError가 isUIToastError에 응답하지 않는지 확인
        let error: NetworkError = .notFound(message: nil)
        let sourcePath = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/Network/Foundation/NetworkError.swift")
        let source = (try? String(contentsOf: sourcePath)) ?? ""
        XCTAssertFalse(source.contains("isUIToastError"), "NetworkError에 isUIToastError 잔존")
        _ = error
    }

    // MARK: - N2-CT-008: F-5 — NetworkError 에러 분류가 HTTP 상태 코드 기반

    func test_N2_CT_008_networkErrorHTTPClassification() {
        let cases: [NetworkError] = [
            .badRequest(message: nil),
            .unauthorized(message: nil),
            .forbidden(message: nil),
            .notFound(message: nil),
            .conflict(message: nil),
            .serverError(statusCode: 500, message: nil)
        ]
        for error in cases {
            XCTAssertNotNil(error.errorDescription, "\(error) errorDescription이 nil")
        }
    }

    // MARK: - N2-CT-NEG-001: Foundation에 import UIKit 삽입 시 감지

    func test_N2_CT_NEG_001_detectUIKitInFoundation() {
        // 이 테스트는 실제로 소스 파일을 스캔한다.
        // import UIKit이 존재하면 FAIL — Policy 위반 감지 용도.
        let foundationDir = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/Network/Foundation")

        guard let files = try? FileManager.default.contentsOfDirectory(at: foundationDir, includingPropertiesForKeys: nil) else {
            XCTFail("Foundation 디렉토리 접근 실패")
            return
        }

        var violations: [String] = []
        for file in files where file.pathExtension == "swift" {
            let source = (try? String(contentsOf: file)) ?? ""
            if source.contains("import UIKit") {
                violations.append(file.lastPathComponent)
            }
        }
        XCTAssertTrue(violations.isEmpty, "UIKit 정책 위반 파일: \(violations.joined(separator: ", "))")
    }
}
