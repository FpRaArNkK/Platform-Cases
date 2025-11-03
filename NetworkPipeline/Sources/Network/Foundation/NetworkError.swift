import Foundation

/// 네트워크 계층이 외부로 전달하는 표준 오류 모델.
public enum NetworkError: Error, Sendable {

    // MARK: - Client
    case clientError(statusCode: Int, message: String?)
    case badRequest(message: String?)
    case unauthorized(message: String?)
    case forbidden(message: String?)
    case notFound(message: String?)
    case conflict(message: String?)

    // MARK: - Server
    case serverError(statusCode: Int, message: String?)

    // MARK: - Connection
    case timeout
    case noInternet

    // MARK: - Parsing
    case decodingError(message: String?)
    case encodingFailed(EncodingFailure)

    // MARK: - Unknown
    case unknown(statusCode: Int?, message: String?)
}

// MARK: - Read-Only Metadata

extension NetworkError {
    public var kind: String {
        switch self {
        case .clientError:
            return "client_error"
        case .badRequest:
            return "bad_request"
        case .unauthorized:
            return "unauthorized"
        case .forbidden:
            return "forbidden"
        case .notFound:
            return "not_found"
        case .conflict:
            return "conflict"
        case .serverError:
            return "server_error"
        case .timeout:
            return "timeout"
        case .noInternet:
            return "no_internet"
        case .decodingError:
            return "decoding_error"
        case .encodingFailed:
            return "encoding_failed"
        case .unknown:
            return "unknown"
        }
    }

    public var statusCode: Int? {
        switch self {
        case .clientError(let statusCode, _), .serverError(let statusCode, _):
            return statusCode
        case .badRequest:
            return 400
        case .unauthorized:
            return 401
        case .forbidden:
            return 403
        case .notFound:
            return 404
        case .conflict:
            return 409
        case .unknown(let statusCode, _):
            return statusCode
        case .timeout, .noInternet, .decodingError, .encodingFailed:
            return nil
        }
    }

    public var message: String? {
        switch self {
        case .clientError(_, let message),
             .badRequest(let message),
             .unauthorized(let message),
             .forbidden(let message),
             .notFound(let message),
             .conflict(let message),
             .serverError(_, let message),
             .decodingError(let message),
             .unknown(_, let message):
            return message
        case .encodingFailed(let failure):
            return failure.message
        case .timeout, .noInternet:
            return nil
        }
    }
}

// MARK: - HTTP Status Mapping

extension NetworkError {
    /// HTTP status code를 NetworkError case로 정리한다.
    static func from(statusCode: Int, message: String?) -> NetworkError {
        switch statusCode {
        case 400: return .badRequest(message: message)
        case 401: return .unauthorized(message: message)
        case 403: return .forbidden(message: message)
        case 404: return .notFound(message: message)
        case 409: return .conflict(message: message)
        case 400..<500: return .clientError(statusCode: statusCode, message: message)
        case 500..<600: return .serverError(statusCode: statusCode, message: message)
        default: return .unknown(statusCode: statusCode, message: message)
        }
    }
}

// MARK: - URL Error Mapping

extension NetworkError {
    /// URLSession 계열 오류를 NetworkError로 통일한다.
    static func from(urlError: URLError) -> NetworkError {
        switch urlError.code {
        case .timedOut:
            return .timeout
        case .notConnectedToInternet, .networkConnectionLost:
            return .noInternet
        default:
            return .unknown(statusCode: nil, message: urlError.localizedDescription)
        }
    }
}

// MARK: - Error Description

extension NetworkError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .clientError(let statusCode, let message),
             .serverError(let statusCode, let message):
            return "[\(statusCode)] \(message ?? "오류 발생")"
        case .badRequest(let message):
            return "[400] \(message ?? "잘못된 요청입니다.")"
        case .unauthorized(let message):
            return "[401] \(message ?? "인증이 필요합니다.")"
        case .forbidden(let message):
            return "[403] \(message ?? "권한이 없습니다.")"
        case .notFound(let message):
            return "[404] \(message ?? "요청한 리소스를 찾을 수 없습니다.")"
        case .conflict(let message):
            return "[409] \(message ?? "요청이 충돌되었습니다.")"
        case .timeout:
            return "요청 시간이 초과되었습니다."
        case .noInternet:
            return "네트워크 연결이 없습니다."
        case .decodingError(let message):
            return "디코딩 실패: \(message ?? "JSON 변환 오류")"
        case .encodingFailed(let failure):
            return "인코딩 실패: \(failure.message)"
        case .unknown(let statusCode, let message):
            return "[\(statusCode ?? 0)] \(message ?? "알 수 없는 오류 발생")"
        }
    }
}
