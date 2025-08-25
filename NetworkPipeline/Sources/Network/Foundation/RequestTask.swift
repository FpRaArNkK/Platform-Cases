import Foundation

/// API 요청 타입을 정의하는 Enum
public enum RequestTask: Sendable {
    /// 단순한 요청 (ex: GET /users)
    case requestPlain
    /// URL 쿼리 또는 JSON 바디 파라미터를 포함한 요청
    case requestParameters(encoding: ParameterEncoding)
    /// JSON Data를 요청 바디로 전달
    case requestJSONBody(body: Data)
    /// Multipart 파일 업로드 요청 — Data만 수신 (UIKit 의존 제거)
    case uploadMultipart(jsons: [MultipartJSON], files: [MultipartFile], additionalFields: [String: String])

    /// URLRequest를 구성하는 메서드
    func configureURLRequest(_ request: URLRequest) throws -> URLRequest {
        var modified = request

        switch self {
        case .requestPlain:
            break

        case .requestParameters(let encoding):
            modified = try encoding.encode(modified)

        case .requestJSONBody(let body):
            modified.httpBody = body
            modified.setValue("application/json", forHTTPHeaderField: "Content-Type")

        case let .uploadMultipart(jsonItems, files, additionalFields):
            let boundary = "Boundary-\(UUID().uuidString)"
            modified.setValue("multipart/form-data; boundary=\(boundary)", forHTTPHeaderField: "Content-Type")
            modified.httpBody = buildMultipartBody(
                jsonItems: jsonItems,
                files: files,
                additionalFields: additionalFields,
                boundary: boundary
            )
        }

        return modified
    }
}

// MARK: - Private

private extension RequestTask {
    func buildMultipartBody(
        jsonItems: [MultipartJSON],
        files: [MultipartFile],
        additionalFields: [String: String],
        boundary: String
    ) -> Data {
        var body = Data()

        for (key, value) in additionalFields {
            body.append(Data("--\(boundary)\r\n".utf8))
            body.append(Data("Content-Disposition: form-data; name=\"\(key)\"\r\n\r\n".utf8))
            body.append(Data("\(value)\r\n".utf8))
        }

        for item in jsonItems {
            body.append(Data("--\(boundary)\r\n".utf8))
            body.append(Data("Content-Disposition: form-data; name=\"\(item.jsonName)\"\r\n".utf8))
            body.append(Data("Content-Type: application/json\r\n\r\n".utf8))
            body.append(item.data)
            body.append(Data("\r\n".utf8))
        }

        for file in files {
            body.append(Data("--\(boundary)\r\n".utf8))
            body.append(Data("Content-Disposition: form-data; name=\"\(file.fieldName)\"; filename=\"\(file.fileName)\"\r\n".utf8))
            body.append(Data("Content-Type: \(file.mimeType)\r\n\r\n".utf8))
            body.append(file.data)
            body.append(Data("\r\n".utf8))
        }

        body.append(Data("--\(boundary)--\r\n".utf8))
        return body
    }
}
