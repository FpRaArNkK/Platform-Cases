import Foundation

public enum RequestParameters: Sendable {
    case queryItems([String: String])
    case jsonBody(Data)

    enum ApplyError: Error {
        case invalidURL(String)
    }

    func apply(to request: URLRequest) throws -> URLRequest {
        var modified = request

        switch self {
        case .queryItems(let items):
            guard let url = request.url,
                  var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
                throw ApplyError.invalidURL("Invalid URL")
            }
            components.queryItems = items.map { key, value in
                URLQueryItem(name: key, value: value)
            }
            guard let finalURL = components.url else {
                throw ApplyError.invalidURL("Failed to construct final URL")
            }
            modified.url = finalURL

        case .jsonBody(let body):
            modified.httpBody = body
            if modified.value(forHTTPHeaderField: "Content-Type") == nil {
                modified.setValue("application/json", forHTTPHeaderField: "Content-Type")
            }
        }

        return modified
    }
}
