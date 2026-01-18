package codewebers.read_story

import kotlin.math.abs
import kotlin.math.min

object DTWAligner {

    fun align(
        frames: Array<FloatArray>,   // [T, D]
        target: Array<FloatArray>    // [N, D]
    ): Float {
        val T = frames.size
        val N = target.size

        val dp = Array(T + 1) { FloatArray(N + 1) { Float.POSITIVE_INFINITY } }
        dp[0][0] = 0f

        for (t in 1..T) {
            for (n in 1..N) {
                val cost = cosineDistance(frames[t - 1], target[n - 1])
                dp[t][n] = cost + min(
                    dp[t - 1][n],
                    min(dp[t][n - 1], dp[t - 1][n - 1])
                )
            }
        }

        val norm = dp[T][N] / (T + N)
        return (1f - norm).coerceIn(0f, 1f)
    }

    private fun cosineDistance(a: FloatArray, b: FloatArray): Float {
        var dot = 0f
        var na = 0f
        var nb = 0f
        for (i in a.indices) {
            dot += a[i] * b[i]
            na += a[i] * a[i]
            nb += b[i] * b[i]
        }
        return 1f - (dot / (kotlin.math.sqrt(na) * kotlin.math.sqrt(nb) + 1e-6f))
    }
}