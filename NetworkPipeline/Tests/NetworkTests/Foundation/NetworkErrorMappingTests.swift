import XCTest
@testable import Network

final class NetworkErrorMappingTests: XCTestCase {

    // MARK: - HTTP Status

    func test_statusCodeFactoryCoversAllExpectedBranches() {
        let badRequestError = NetworkError.from(statusCode: 400, message: "bad")
        if case .badRequest(let message) = badRequestError {
            XCTAssertEqual(message, "bad")
        } else {
            XCTFail("400 상태 코드는 .badRequest여야 한다.")
        }

        let unauthorizedError = NetworkError.from(statusCode: 401, message: "unauth")
        if case .unauthorized(let message) = unauthorizedError {
            XCTAssertEqual(message, "unauth")
        } else {
            XCTFail("401 상태 코드는 .unauthorized여야 한다.")
        }

        let forbiddenError = NetworkError.from(statusCode: 403, message: "forbid")
        if case .forbidden(let message) = forbiddenError {
            XCTAssertEqual(message, "forbid")
        } else {
            XCTFail("403 상태 코드는 .forbidden이어야 한다.")
        }

        let notFoundError = NetworkError.from(statusCode: 404, message: "missing")
        if case .notFound(let message) = notFoundError {
            XCTAssertEqual(message, "missing")
        } else {
            XCTFail("404 상태 코드는 .notFound여야 한다.")
        }

        let conflictError = NetworkError.from(statusCode: 409, message: "conflict")
        if case .conflict(let message) = conflictError {
            XCTAssertEqual(message, "conflict")
        } else {
            XCTFail("409 상태 코드는 .conflict여야 한다.")
        }

        let clientError = NetworkError.from(statusCode: 422, message: "entity")
        if case .clientError(let statusCode, let message) = clientError {
            XCTAssertEqual(statusCode, 422)
            XCTAssertEqual(message, "entity")
        } else {
            XCTFail("422 상태 코드는 .clientError여야 한다.")
        }

        let serverError = NetworkError.from(statusCode: 500, message: "server")
        if case .serverError(let statusCode, let message) = serverError {
            XCTAssertEqual(statusCode, 500)
            XCTAssertEqual(message, "server")
        } else {
            XCTFail("500 상태 코드는 .serverError여야 한다.")
        }

        let unknownError = NetworkError.from(statusCode: 200, message: "ok")
        if case .unknown(let statusCode, let message) = unknownError {
            XCTAssertEqual(statusCode, 200)
            XCTAssertEqual(message, "ok")
        } else {
            XCTFail("분류 대상이 아닌 상태 코드는 .unknown이어야 한다.")
        }
    }

    func test_metadataAccessorsExposeExpectedValuesForHTTPCases() {
        let cases: [(NetworkError, String, Int?, String?)] = [
            (.badRequest(message: "bad"), "bad_request", 400, "bad"),
            (.unauthorized(message: "unauth"), "unauthorized", 401, "unauth"),
            (.forbidden(message: "forbid"), "forbidden", 403, "forbid"),
            (.notFound(message: "missing"), "not_found", 404, "missing"),
            (.conflict(message: "conflict"), "conflict", 409, "conflict"),
            (.clientError(statusCode: 422, message: "entity"), "client_error", 422, "entity"),
            (.serverError(statusCode: 500, message: "server"), "server_error", 500, "server")
        ]

        for (error, expectedKind, expectedCode, expectedMessage) in cases {
            XCTAssertEqual(error.kind, expectedKind)
            XCTAssertEqual(error.statusCode, expectedCode)
            XCTAssertEqual(error.message, expectedMessage)
        }
    }

    func test_metadataAccessorsExposeExpectedValuesForNonHTTPCases() {
        let encodingFailure = EncodingFailure(message: "encode failed")
        let cases: [(NetworkError, String, Int?, String?)] = [
            (.timeout, "timeout", nil, nil),
            (.noInternet, "no_internet", nil, nil),
            (.decodingError(message: "decode failed"), "decoding_error", nil, "decode failed"),
            (.encodingFailed(encodingFailure), "encoding_failed", nil, "encode failed"),
            (.unknown(statusCode: nil, message: "mystery"), "unknown", nil, "mystery"),
            (.unknown(statusCode: 599, message: "edge"), "unknown", 599, "edge")
        ]

        for (error, expectedKind, expectedCode, expectedMessage) in cases {
            XCTAssertEqual(error.kind, expectedKind)
            XCTAssertEqual(error.statusCode, expectedCode)
            XCTAssertEqual(error.message, expectedMessage)
        }
    }

    func test_metadataAccessorsDoNotChangeLocalizedErrorDescriptions() {
        let errors: [NetworkError] = [
            .badRequest(message: nil),
            .serverError(statusCode: 500, message: "server"),
            .timeout,
            .encodingFailed(EncodingFailure(message: "encode failed"))
        ]

        for error in errors {
            XCTAssertNotNil(error.errorDescription)
        }
    }
}
