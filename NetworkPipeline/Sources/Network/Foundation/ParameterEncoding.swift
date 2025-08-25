import Foundation

/// HTTP 요청의 파라미터 인코딩 방식 정의
public enum ParameterEncoding: Sendable {
    case url(queryItems: [String: String])
    case json(body: Data)

    enum EncodingError: Error {
        case invalidURL(String)
    }

    /// URLRequest에 파라미터를 인코딩하는 메서드
    func encode(_ request: URLRequest) throws -> URLRequest {
        var modifiedRequest = request

        switch self {
        case .url(let queryItems):
            guard let url = request.url,
                  var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
                throw EncodingError.invalidURL("Invalid URL")
            }
            components.queryItems = queryItems.map { key, value in
                URLQueryItem(name: key, value: value)
            }
            guard let finalURL = components.url else {
                throw EncodingError.invalidURL("Failed to construct final URL")
            }
            modifiedRequest.url = finalURL

        case .json(let body):
            modifiedRequest.httpBody = body
            if modifiedRequest.value(forHTTPHeaderField: "Content-Type") == nil {
                modifiedRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
            }
        }

        return modifiedRequest
    }
}
