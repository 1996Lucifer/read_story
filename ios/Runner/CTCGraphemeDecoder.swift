import Foundation

/**
 * Simple CTC decoder for grapheme-based ASR
 * Input: logits [T][V]
 * Output: decoded string
 */
class CTCGraphemeDecoder {
    private let idToToken: [Int: String]
    private let blankId: Int

    private init(idToToken: [Int: String], blankId: Int) {
        self.idToToken = idToToken
        self.blankId = blankId
    }

    /**
     * Loads grapheme vocab JSON
     * Example:
     * { "अ": 1, "ह": 2, "<pad>": 0 }
     */
    static func fromJson(_ json: String) -> CTCGraphemeDecoder? {
        guard let data = json.data(using: .utf8),
              let obj = try? JSONSerialization.jsonObject(with: data, options: []) as? [String: Int] else {
            return nil
        }

        var map = [Int: String]()
        for (key, value) in obj {
            map[value] = key
        }

        var blank = 0
        if let blankEntry = map.first(where: { $0.value.isEmpty || $0.value == "<pad>" || $0.value == "<blank>" }) {
            blank = blankEntry.key
        }

        return CTCGraphemeDecoder(idToToken: map, blankId: blank)
    }

    func decode(logits: [[Float]]) -> String {
        var out = ""
        var prev = -1

        for frame in logits {
            var maxIdx = 0
            var maxVal = frame[0]

            for (i, val) in frame.enumerated() {
                if val > maxVal {
                    maxVal = val
                    maxIdx = i
                }
            }

            if maxIdx != prev && maxIdx != blankId {
                out += idToToken[maxIdx] ?? ""
            }
            prev = maxIdx
        }

        return out
    }
}
