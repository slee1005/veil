import Foundation

enum L10n {
    static let isEnglish = (ProcessInfo.processInfo.environment["VEIL_DEMO_OUTPUT"] != nil
                           && ProcessInfo.processInfo.environment["VEIL_DEMO_LANGUAGE"] == "en")
        || (Bundle.main.object(forInfoDictionaryKey: "VeilLanguage") as? String) == "en"

    static func text(_ korean: String, _ english: String) -> String {
        isEnglish ? english : korean
    }

    static func maskName(_ number: Int) -> String {
        text("가림창 \(number)", "Mask \(number)")
    }
}

func tr(_ korean: String, _ english: String) -> String { L10n.text(korean, english) }
