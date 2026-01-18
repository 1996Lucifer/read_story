package codewebers.read_story

object AudioPreprocessor {

    fun process(input: FloatArray): FloatArray {
        val out = FloatArray(input.size)
        val alpha = 0.97f
        out[0] = input[0]
        for (i in 1 until input.size) {
            out[i] = input[i] - alpha * input[i - 1]
        }
        return out
    }

    fun padSilence(input: FloatArray, pad: Int): FloatArray {
        val out = FloatArray(input.size + pad * 2)
        System.arraycopy(input, 0, out, pad, input.size)
        return out
    }
}