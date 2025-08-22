import Foundation

/// 응답 상태코드를 검증하는 인터셉터
package struct ResponseValidatorInterceptor: Interceptor {
    package let priority: InterceptorPriority = .normal

    package func validate(response: URLResponse, data: Data) async throws {
        guard let httpResponse = response as? HTTPURLResponse else {
            throw NetworkError.unknown(statusCode: nil, message: "Invalid response")
        }

        let statusCode = httpResponse.statusCode
        guard !(200..<300).contains(statusCode) else { return }

        let message = (try? JSONDecoder().decode(ErrorResponse.self, from: data))?.message
        throw NetworkError.from(statusCode: statusCode, message: message)
    }
}

// MARK: - ErrorResponse (로컬 정의 — Domain import 제거)

private struct ErrorResponse: Decodable {
    let message: String
}
