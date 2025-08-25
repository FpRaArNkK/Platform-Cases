import Foundation

/// 멀티파트 업로드 파일을 정의하는 구조체
public struct MultipartFile: Sendable {
    let fieldName: String
    let fileName: String
    let mimeType: String
    let data: Data
}

/// 멀티파트 업로드 JSON을 정의하는 구조체
public struct MultipartJSON: Sendable {
    let jsonName: String
    let data: Data
}
