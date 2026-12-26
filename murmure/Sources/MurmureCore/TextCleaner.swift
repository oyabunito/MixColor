import Foundation

/// Nettoie la sortie brute de Whisper.
public enum TextCleaner {
    /// Phrases que Whisper invente sur du silence (issues de sous-titres).
    private static let hallucinations = [
        #"sous[- ]titr\w* .*(amara|communauté|radio-canada|st'? ?501)"#,
        #"^merci d'avoir regardé( cette vidéo)?$"#,
        #"^abonnez-vous( à la chaîne)?$"#,
        #"^thanks? (you )?for watching$"#,
        #"^subtitles by .*"#,
    ]

    private static let filler = #"(?:euh+|heu+|hum+|hmm+)"#

    public static func clean(_ raw: String, removeFillers: Bool = true) -> String {
        var text = raw.replacingOccurrences(of: "’", with: "'")
        // [Musique], *rires*, ♪
        text = replace(#"\[[^\]]*\]|\*[^*]*\*|♪"#, in: text, with: " ")
        text = collapse(text)

        let bare = text.trimmingCharacters(in: CharacterSet(charactersIn: " .!?…"))
        if hallucinations.contains(where: { matches($0, bare) }) { return "" }

        if removeFillers {
            // En début de phrase : on remet la majuscule sur le mot suivant.
            text = capitalizeAfterFiller(text)
            text = replace(#"(?:,\s*)?(?<![\p{L}'-])"# + filler + #"(?![\p{L}'-])(?:\s*(?:,|…|\.{3}))?"#,
                           in: text, with: " ")
            text = collapse(text)
        }
        // Il ne reste que de la ponctuation.
        guard text.contains(where: { $0.isLetter || $0.isNumber }) else { return "" }
        return text
    }

    private static func capitalizeAfterFiller(_ text: String) -> String {
        let pattern = #"(^|[.!?…]\s+)(?:"# + filler + #"(?![\p{L}'-])[,.…\s]*)+(\p{L})"#
        let regex = try! NSRegularExpression(pattern: pattern, options: .caseInsensitive)
        var result = text
        for match in regex.matches(in: text, range: NSRange(text.startIndex..., in: text)).reversed() {
            let source = text as NSString
            let fixed = source.substring(with: match.range(at: 1))
                + source.substring(with: match.range(at: 2)).uppercased()
            result = (result as NSString).replacingCharacters(in: match.range, with: fixed)
        }
        return result
    }

    private static func collapse(_ text: String) -> String {
        let spaced = replace(#"\s+"#, in: text, with: " ")
        return replace(#" +([,.])(?!\d)"#, in: spaced, with: "$1")
            .trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func replace(_ pattern: String, in text: String, with template: String) -> String {
        text.replacingOccurrences(of: pattern, with: template, options: [.regularExpression, .caseInsensitive])
    }

    private static func matches(_ pattern: String, _ text: String) -> Bool {
        text.range(of: pattern, options: [.regularExpression, .caseInsensitive]) != nil
    }
}
