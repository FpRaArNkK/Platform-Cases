import Foundation

/// 멀티파트 업로드 파일을 정의하는 구조체
public struct MultipartFile: Sendable {
    public let fieldName: String
    public let fileName: String
    public let mimeType: String
    public let data: Data

    public init(fieldName: String, fileName: String, mimeType: String, data: Data) {
        self.fieldName = fieldName
        self.fileName = fileName
        self.mimeType = mimeType
        self.data = data
    }
}

/// 멀티파트 업로드 JSON을 정의하는 구조체
public struct MultipartJSON: Sendable {
    public let jsonName: String
    public let data: Data

    public init(jsonName: String, data: Data) {
        self.jsonName = jsonName
        self.data = data
    }
}
