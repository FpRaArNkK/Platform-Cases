import Foundation

/// 네트워크 오류 정의 — HTTP 상태 코드 기반 분류만. UI side-effect 없음.
public enum NetworkError: Error, Sendable {

    // MARK: - Client Errors (400 ~ 499)
    case clientError(statusCode: Int, message: String?)
    case badRequest(message: String?)     // 400
    case unauthorized(message: String?)   // 401
    case forbidden(message: String?)      // 403
    case notFound(message: String?)       // 404
    case conflict(message: String?)       // 409

    // MARK: - Server Errors (500 ~ 599)
    case serverError(statusCode: Int, message: String?)

    // MARK: - Connection Errors
    case timeout
    case noInternet

    // MARK: - Parsing Errors
    case decodingError(message: String?)
    case encodingFailed(EncodingFailure)

    // MARK: - Unknown Errors
    case unknown(statusCode: Int?, message: String?)
}

// MARK: - StatusCode Factory (SA-3)

extension NetworkError {
    /// statusCode → case 단일 변환점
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

// MARK: - URLError Factory (SA-11)

extension NetworkError {
    /// URLError → NetworkError 매핑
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
