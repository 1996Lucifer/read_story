import Foundation
import Accelerate

class AudioUtils {

    static func rms(buffer: [Float]) -> Float {
        var sum: Float = 0
        vDSP_sve(buffer, 1, &sum, vDSP_Length(buffer.count))
        let mean = sum / Float(buffer.count)

        var sumSq: Float = 0
        vDSP_svesq(buffer, 1, &sumSq, vDSP_Length(buffer.count))
        return sqrt(sumSq / Float(buffer.count))
    }

    // Smooth RMS function ported from Kotlin
    // private var smoothedRms = 0.0
    // smoothedRms = smoothedRms * 0.30 + raw * 0.70
    static func smoothRms(_ current: Float, previous: Float) -> Float {
        return previous * 0.30 + current * 0.70
    }

    static func normalizeText(_ text: String) -> String {
        var str = text.precomposedStringWithCanonicalMapping

        // Remove spaces, punctuation, digits
        str = str.replacingOccurrences(of: "[\\s,।॥\\|०-९0-9]+", with: "", options: .regularExpression)
        str = str.replacingOccurrences(of: "॑", with: "")
        str = str.replacingOccurrences(of: "॒", with: "")
        str = str.replacingOccurrences(of: "\u{200D}", with: "")
        str = str.replacingOccurrences(of: "\u{200C}", with: "")

        // Normalize vowel variations
        str = str.replacingOccurrences(of: "ी", with: "ि")
        str = str.replacingOccurrences(of: "ू", with: "ु")
        str = str.replacingOccurrences(of: "े", with: "ा")
        str = str.replacingOccurrences(of: "ै", with: "ा")
        str = str.replacingOccurrences(of: "ो", with: "ा")
        str = str.replacingOccurrences(of: "ौ", with: "ा")

        // Consonants for regex lookahead/lookbehind
        let consonants = "[कखगघङचछजझञटठडढणतथदधनपफबभमयरलवशषसह]"

        // Normalize nasal conjuncts to anusvara
        // Note: Swift regex doesn't support lookbehind/lookahead consistently across all versions/API levels easily in string replacement without NSRegularExpression
        // But for simple replacements we can try to chain them or use NSRegularExpression if needed.
        // For now, let's use a simple approach or NSRegularExpression helper.

        str = replaceRegex("म्(?=\(consonants))", with: "ं", in: str)
        str = replaceRegex("न्(?=\(consonants))", with: "ं", in: str)
        str = replaceRegex("ण्(?=\(consonants))", with: "ं", in: str)
        str = replaceRegex("ङ्(?=\(consonants))", with: "ं", in: str)
        str = replaceRegex("ञ्(?=\(consonants))", with: "ं", in: str)

        // Word ending nasals - harder to check "word ending" in a string without spaces effectively if we just stripped spaces?
        // Wait, the Kotlin code strips spaces BEFORE these checks.
        // "accumulatedText += cleanedText" -> cleanedText has no spaces.
        // So effectively the string is one long sequence of chars.
        // Kotlin: .replace(Regex("म्(?!$consonants)"), "ं")
        // This effectively means "m not followed by consonant" -> could be end of string or followed by vowel (but vowels are normalized too)

        str = replaceRegex("म्(?!\(consonants))", with: "ं", in: str)
        str = replaceRegex("न्(?!\(consonants))", with: "ं", in: str)
        str = replaceRegex("ण्(?!\(consonants))", with: "ं", in: str)
        str = replaceRegex("ङ्(?!\(consonants))", with: "ं", in: str)
        str = replaceRegex("ञ्(?!\(consonants))", with: "ं", in: str)

        // Remove halant not before consonant
        str = replaceRegex("्(?!\(consonants))", with: "", in: str)

        // Visarga -> ha
        str = str.replacingOccurrences(of: "ः", with: "ह")

        // Dental/Retroflex
        str = str.replacingOccurrences(of: "ट", with: "त")
        str = str.replacingOccurrences(of: "ड", with: "द")
        str = str.replacingOccurrences(of: "ण", with: "न")

        return str.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func replaceRegex(_ pattern: String, with template: String, in text: String) -> String {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: []) else { return text }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        return regex.stringByReplacingMatches(in: text, options: [], range: range, withTemplate: template)
    }
}
