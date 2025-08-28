import XCTest
@testable import Network

final class N10ErrorFactoryTests: XCTestCase {

    // MARK: - N10-EF-001: TG-2

    func test_N10_EF_001_networkErrorFactoryCoversAllStatusCodeBranches() {
        let error400 = NetworkError.from(statusCode: 400, message: "bad")
        if case .badRequest(let message) = error400 {
            XCTAssertEqual(message, "bad")
        } else {
            XCTFail("[N10-EF-001] 400은 .badRequest여야 함")
        }

        let error401 = NetworkError.from(statusCode: 401, message: "unauth")
        if case .unauthorized(let message) = error401 {
            XCTAssertEqual(message, "unauth")
        } else {
            XCTFail("[N10-EF-001] 401은 .unauthorized여야 함")
        }

        let error403 = NetworkError.from(statusCode: 403, message: "forbid")
        if case .forbidden(let message) = error403 {
            XCTAssertEqual(message, "forbid")
        } else {
            XCTFail("[N10-EF-001] 403은 .forbidden여야 함")
        }

        let error404 = NetworkError.from(statusCode: 404, message: "missing")
        if case .notFound(let message) = error404 {
            XCTAssertEqual(message, "missing")
        } else {
            XCTFail("[N10-EF-001] 404는 .notFound여야 함")
        }

        let error409 = NetworkError.from(statusCode: 409, message: "conflict")
        if case .conflict(let message) = error409 {
            XCTAssertEqual(message, "conflict")
        } else {
            XCTFail("[N10-EF-001] 409는 .conflict여야 함")
        }

        let error422 = NetworkError.from(statusCode: 422, message: "entity")
        if case .clientError(let statusCode, let message) = error422 {
            XCTAssertEqual(statusCode, 422)
            XCTAssertEqual(message, "entity")
        } else {
            XCTFail("[N10-EF-001] 422는 .clientError여야 함")
        }

        let error500 = NetworkError.from(statusCode: 500, message: "server")
        if case .serverError(let statusCode, let message) = error500 {
            XCTAssertEqual(statusCode, 500)
            XCTAssertEqual(message, "server")
        } else {
            XCTFail("[N10-EF-001] 500은 .serverError여야 함")
        }

        let error200 = NetworkError.from(statusCode: 200, message: "ok")
        if case .unknown(let statusCode, let message) = error200 {
            XCTAssertEqual(statusCode, 200)
            XCTAssertEqual(message, "ok")
        } else {
            XCTFail("[N10-EF-001] 200은 .unknown이어야 함")
        }
    }
}
