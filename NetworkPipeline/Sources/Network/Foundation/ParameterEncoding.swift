import Foundation

/// HTTP 요청의 파라미터 인코딩 방식 정의
public enum ParameterEncoding {
    case url
    case json

    enum EncodingError: Error {
        case invalidURL(String)
    }

    /// URLRequest에 파라미터를 인코딩하는 메서드
    func encode(_ request: URLRequest, with parameters: [String: Any]) throws -> URLRequest {
        var modifiedRequest = request

        switch self {
        case .url:
            guard let url = request.url,
                  var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
                throw EncodingError.invalidURL("Invalid URL")
            }
            components.queryItems = parameters.map { key, value in
                let stringValue = (value as? CustomStringConvertible)?.description ?? "\(value)"
                return URLQueryItem(name: key, value: stringValue)
            }
            guard let finalURL = components.url else {
                throw EncodingError.invalidURL("Failed to construct final URL")
            }
            modifiedRequest.url = finalURL

        case .json:
            modifiedRequest.httpBody = try JSONSerialization.data(withJSONObject: parameters)
            if modifiedRequest.value(forHTTPHeaderField: "Content-Type") == nil {
                modifiedRequest.setValue("application/json", forHTTPHeaderField: "Content-Type")
            }
        }

        return modifiedRequest
    }
}
