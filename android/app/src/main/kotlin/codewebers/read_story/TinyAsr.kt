package codewebers.read_story

import java.io.File
import java.io.InputStream
import java.util.zip.GZIPInputStream
import org.json.JSONArray
import org.json.JSONObject

/**
 * On-device recogniser for Sanskrit (TinyASR, 16 kHz mono).
 *
 * Not thread-safe: make every call from one and the same thread.
 */
class TinyAsr(modelPath: String, vadPath: String, private val language: String) {

    private var models = nativeLoad(modelPath, vadPath)
    private var session = 0L
    private val transcript = Transcript()

    /** Number of fast cores in use (0: unknown, one thread). */
    val fastCores: Int = nativeUseBigCores(models)

    /** Everything heard since the last [reset]. */
    val text: String get() = transcript.text

    /** Feeds audio in [-1, 1]. Returns true if [text] may have changed. */
    fun push(pcm: FloatArray, count: Int = pcm.size): Boolean {
        if (models == 0L) return false
        if (session == 0L) session = nativeNewSession(models, language)
        val json = nativePush(session, pcm, count) ?: return false
        return transcript.apply(String(json, Charsets.UTF_8))
    }

    /** The reader stopped: settles the last words. The next [push] starts a new recording, [text] stays. */
    fun finish(): Boolean {
        if (session == 0L) return false
        val json = nativeFinish(session)
        nativeFreeSession(session)
        session = 0L
        return json != null && transcript.apply(String(json, Charsets.UTF_8))
    }

    /** Forgets what was heard (retry, new sentence). */
    fun reset() {
        if (session != 0L) nativeFreeSession(session)
        session = 0L
        transcript.clear()
    }

    fun close() {
        reset()
        if (models != 0L) nativeFree(models)
        models = 0L
    }

    /** Final words plus the not yet final ones, built from the library's JSON events. */
    class Transcript {
        private val done = StringBuilder()
        private var open = ""

        val text: String get() = (done.toString() + open).trim()

        fun clear() {
            done.setLength(0)
            open = ""
        }

        fun apply(json: String): Boolean {
            val events = JSONArray(json)
            var changed = false
            for (i in 0 until events.length()) {
                val event = events.getJSONObject(i)
                when (event.getString("type")) {
                    "commit" -> {
                        done.append(join(event.optJSONArray("words")))
                        open = ""
                        // Scoring looks at the newest words only; long sessions must not grow without end.
                        if (done.length > 2 * KEEP) done.delete(0, done.length - KEEP)
                        changed = true
                    }
                    "partial" -> {
                        open = join(event.optJSONArray("open")) + join(event.optJSONArray("tail"))
                        changed = true
                    }
                }
            }
            return changed
        }

        private fun join(words: JSONArray?): String {
            if (words == null) return ""
            val b = StringBuilder()
            for (i in 0 until words.length()) {
                val word: JSONObject = words.getJSONObject(i)
                if (!word.optBoolean("join")) b.append(' ')
                b.append(word.getString("text"))
            }
            return b.toString()
        }

        private companion object {
            const val KEEP = 400
        }
    }

    companion object {
        init {
            System.loadLibrary("read_story_asr")
        }

        /** Unpacks a .gz asset once per [version]; a half-written file is never used. */
        fun unpack(open: () -> InputStream, dir: File, name: String, version: String): File {
            val out = File(dir, "$version-$name")
            if (out.exists()) return out
            dir.listFiles { f -> f.name.endsWith("-$name") }?.forEach { it.delete() }
            val part = File(dir, "$name.part")
            GZIPInputStream(open(), 1 shl 16).use { i -> part.outputStream().use { i.copyTo(it, 1 shl 16) } }
            check(part.renameTo(out)) { "Could not store $name" }
            return out
        }

        @JvmStatic private external fun nativeLoad(model: String, vad: String): Long
        @JvmStatic private external fun nativeUseBigCores(models: Long): Int
        @JvmStatic private external fun nativeNewSession(models: Long, language: String): Long
        @JvmStatic private external fun nativePush(session: Long, pcm: FloatArray, count: Int): ByteArray?
        @JvmStatic private external fun nativeFinish(session: Long): ByteArray?
        @JvmStatic private external fun nativeFreeSession(session: Long)
        @JvmStatic private external fun nativeFree(models: Long)
    }
}
