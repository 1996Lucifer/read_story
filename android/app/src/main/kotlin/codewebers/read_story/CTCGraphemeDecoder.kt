package codewebers.read_story

import org.json.JSONObject

/**
 * Simple CTC decoder for grapheme-based ASR
 * Input: logits [T][V]
 * Output: decoded string
 */
class CTCGraphemeDecoder private constructor(
    private val idToToken: Map<Int, String>,
    private val blankId: Int
) {

    companion object {

        /**
         * Loads grapheme vocab JSON
         * Example:
         * { "अ": 1, "ह": 2, "<pad>": 0 }
         */
        fun fromJson(json: String): CTCGraphemeDecoder {
            val obj = JSONObject(json)
            val map = mutableMapOf<Int, String>()

            for (key in obj.keys()) {
                map[obj.getInt(key)] = key
            }

            val blank = map.entries.firstOrNull {
                it.value.isEmpty() || it.value == "<pad>" || it.value == "<blank>"
            }?.key ?: 0

            return CTCGraphemeDecoder(map, blank)
        }
    }

    fun decode(logits: Array<FloatArray>): String {
        val out = StringBuilder()
        var prev = -1

        for (frame in logits) {
            var maxIdx = 0
            var maxVal = frame[0]

            for (i in frame.indices) {
                if (frame[i] > maxVal) {
                    maxVal = frame[i]
                    maxIdx = i
                }
            }

            if (maxIdx != prev && maxIdx != blankId) {
                out.append(idToToken[maxIdx] ?: "")
            }
            prev = maxIdx
        }

        return out.toString()
    }

    // Public method to get token by ID (for debugging)
    fun idToToken(id: Int): String {
        return idToToken[id] ?: ""
    }

    fun extractFrameEmbeddings(logits: Array<Array<FloatArray>>): Array<FloatArray> {
        // logits: [1, T, V]
        val frames = logits[0]
        val out = Array(frames.size) { FloatArray(frames[0].size) }

        for (t in frames.indices) {
            out[t] = frames[t]
        }
        return out
    }
}