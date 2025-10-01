import Foundation

/// 테스트에서 반복 쓰는 가벼운 유틸리티 모음.
public enum TestHelper {
    /// 길이만 맞는 임의 문자열을 만든다.
    public static func randomString(length: Int = 10) -> String {
        let letters = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ0123456789"
        return String((0..<length).map { _ in letters.randomElement()! })
    }

    /// 비동기 테스트에서 짧은 지연이 필요할 때 쓴다.
    public static func wait(seconds: TimeInterval) async {
        try? await Task.sleep(nanoseconds: UInt64(seconds * 1_000_000_000))
    }
}
