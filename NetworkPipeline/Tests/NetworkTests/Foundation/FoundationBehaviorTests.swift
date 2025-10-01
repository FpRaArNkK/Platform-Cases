import XCTest
@testable import Network

final class FoundationBehaviorTests: XCTestCase {

    // MARK: - Source Boundaries

    func test_foundationSourcesDoNotImportUIKit() {
        let foundationDirectory = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()   // Foundation/
            .deletingLastPathComponent()   // NetworkTests/
            .deletingLastPathComponent()   // Tests/
            .deletingLastPathComponent()   // NetworkPipeline/
            .appendingPathComponent("Sources/Network/Foundation")

        let fileManager = FileManager.default
        guard let sourceFiles = try? fileManager.contentsOfDirectory(at: foundationDirectory, includingPropertiesForKeys: nil) else {
            XCTFail("Foundation 디렉토리 접근 실패")
            return
        }

        for sourceFile in sourceFiles where sourceFile.pathExtension == "swift" {
            let sourceText = (try? String(contentsOf: sourceFile)) ?? ""
            XCTAssertFalse(sourceText.contains("import UIKit"), "\(sourceFile.lastPathComponent)에 import UIKit가 남아 있습니다.")
        }
    }

    // MARK: - RequestTask

    func test_queryItemsAreEncodedIntoRequestURL() throws {
        let url = URL(string: "https://example.com/api")!
        var request = URLRequest(url: url)
        request.httpMethod = "GET"

        let task = RequestTask.requestParameters(.queryItems(["key": "value"]))
        let configuredRequest = try task.configureURLRequest(request)

        XCTAssertTrue(configuredRequest.url?.absoluteString.contains("key=value") == true)
    }

    func test_jsonBodySetsHTTPBodyAndContentType() throws {
        let url = URL(string: "https://example.com/api")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"

        let body = try JSONSerialization.data(withJSONObject: ["name": "test"])
        let task = RequestTask.requestParameters(.jsonBody(body))
        let configuredRequest = try task.configureURLRequest(request)

        XCTAssertNotNil(configuredRequest.httpBody)
        XCTAssertEqual(configuredRequest.value(forHTTPHeaderField: "Content-Type"), "application/json")
    }

    func test_uploadMultipartSetsMultipartContentType() throws {
        let url = URL(string: "https://example.com/upload")!
        let request = URLRequest(url: url)

        let imageFile = MultipartFile(
            fieldName: "file",
            fileName: "test.jpg",
            mimeType: "image/jpeg",
            data: Data("imagedata".utf8)
        )
        let task = RequestTask.uploadMultipart(jsons: [], files: [imageFile], additionalFields: [:])
        let configuredRequest = try task.configureURLRequest(request)

        XCTAssertTrue(configuredRequest.value(forHTTPHeaderField: "Content-Type")?.hasPrefix("multipart/form-data") == true)
        XCTAssertNotNil(configuredRequest.httpBody)
    }

    // MARK: - RequestParameters

    func test_requestParametersApplyQueryItemsAndJSONBody() throws {
        let url = URL(string: "https://example.com")!

        var request = URLRequest(url: url)
        let queryRequest = try RequestParameters.queryItems(["q": "swift"]).apply(to: request)
        XCTAssertTrue(queryRequest.url?.query?.contains("q=swift") == true)

        request = URLRequest(url: url)
        let jsonBody = try JSONSerialization.data(withJSONObject: ["q": "swift"])
        let bodyRequest = try RequestParameters.jsonBody(jsonBody).apply(to: request)
        XCTAssertNotNil(bodyRequest.httpBody)
    }

    // MARK: - NetworkError

    func test_networkErrorSourceDoesNotContainUIToastFlag() {
        let mirror = Mirror(reflecting: NetworkError.notFound(message: nil))
        let propertyNames = mirror.children.map { $0.label ?? "" }
        XCTAssertFalse(propertyNames.contains("isUIToastError"))

        let sourceFile = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/Network/Foundation/NetworkError.swift")
        let sourceText = (try? String(contentsOf: sourceFile)) ?? ""
        XCTAssertFalse(sourceText.contains("isUIToastError"), "NetworkError에 isUIToastError가 남아 있습니다.")
    }

    func test_networkErrorProvidesDescriptionsForHTTPCases() {
        let httpErrors: [NetworkError] = [
            .badRequest(message: nil),
            .unauthorized(message: nil),
            .forbidden(message: nil),
            .notFound(message: nil),
            .conflict(message: nil),
            .serverError(statusCode: 500, message: nil)
        ]
        for error in httpErrors {
            XCTAssertNotNil(error.errorDescription, "\(error) errorDescription이 nil")
        }
    }

    // MARK: - Negative Case

    func test_detectsUIKitImportsAcrossFoundationSources() {
        let foundationDirectory = URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("Sources/Network/Foundation")

        guard let sourceFiles = try? FileManager.default.contentsOfDirectory(at: foundationDirectory, includingPropertiesForKeys: nil) else {
            XCTFail("Foundation 디렉토리 접근 실패")
            return
        }

        var violatingFiles: [String] = []
        for sourceFile in sourceFiles where sourceFile.pathExtension == "swift" {
            let sourceText = (try? String(contentsOf: sourceFile)) ?? ""
            if sourceText.contains("import UIKit") {
                violatingFiles.append(sourceFile.lastPathComponent)
            }
        }
        XCTAssertTrue(violatingFiles.isEmpty, "UIKit 정책 위반 파일: \(violatingFiles.joined(separator: ", "))")
    }
}
