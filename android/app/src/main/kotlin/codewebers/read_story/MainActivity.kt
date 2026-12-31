package codewebers.read_story

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.media.*
import android.media.audiofx.*
import android.os.Bundle
import android.speech.RecognitionListener
import android.speech.RecognizerIntent
import android.speech.SpeechRecognizer
import android.util.Log
import androidx.core.app.ActivityCompat
import androidx.core.content.ContextCompat
import ai.onnxruntime.*
import io.flutter.embedding.android.FlutterActivity
import io.flutter.plugin.common.EventChannel
import io.flutter.plugin.common.MethodChannel
import java.io.File
import java.nio.FloatBuffer
import java.text.Normalizer
import kotlin.concurrent.thread
import kotlin.math.sqrt
import java.util.concurrent.Executors
import java.util.concurrent.ExecutorService

class MainActivity : FlutterActivity() {

    private val METHOD_CHANNEL = "read_along/methods"
    private val EVENT_CHANNEL = "read_along/events"
    private val PERMISSION_REQUEST_CODE = 100

    // In android/app/src/main/assets/models (not in git, see tools/build_native.sh). Both are gzip files;
    // the ending is not ".gz" because the Android packager unpacks and renames those.
    private val TINY_ASR_MODEL = "sanskrit.tzfz"
    private val TINY_ASR_VAD = "silero_vad.onnxz"

    private val SAMPLE_RATE = 16000
    private val BUFFER_SIZE = 1024
    private val SPEECH_THRESHOLD = 0.002  // Lower threshold for better sensitivity
    private val AUDIO_GAIN = 3.0  // Moderate gain - let AGC handle dynamic range
    private val PRE_EMPHASIS_ALPHA = 0.0f  // DISABLED - reduces quiet speech detection
    private val LOG_AUDIO_DETAILS = false  // CRITICAL: Disable for production performance!
    private val LOG_BUFFER_DETAILS = true  // Show buffer and recognition logs only

    private var actualSampleRate = 16000  // Track actual device sample rate

    private lateinit var env: OrtEnvironment
    private lateinit var session: OrtSession
    private lateinit var decoder: CTCGraphemeDecoder
    private lateinit var sandhiProcessor: SandhiProcessor  // ← SANDHI PROCESSOR ADDED
    private var isOnnxInitialized = false

    // Sanskrit recogniser. Loaded and used only on inferenceExecutor's thread. When its model is not in the
    // assets, the ONNX model above is used instead.
    private var tinyAsr: TinyAsr? = null
    @Volatile private var isTinyAsrReady = false
    // Raised on the main thread by every reset, so that text heard before it is never shown or scored after it.
    @Volatile private var resetCount = 0
    private var textResetCount = 0  // the reset the recogniser's text belongs to (inferenceExecutor only)

    private lateinit var audioManager: AudioManager
    private var recorder: AudioRecord? = null
    private var recordingThread: Thread? = null
    @Volatile private var isRecording = false

    // Use a single-threaded executor for ONNX inference to avoid blocking audio thread
    private val inferenceExecutor: ExecutorService = Executors.newSingleThreadExecutor()

    private var eventSink: EventChannel.EventSink? = null

    private var smoothedRms = 0.0
    private fun smoothRms(raw: Double): Double {
        smoothedRms = smoothedRms * 0.30 + raw * 0.70  // Faster response for speech bursts
        return smoothedRms
    }

    private var targetWords: List<String> = emptyList()
    private val wordScores = mutableMapOf<Int, Float>()
    private var currentWordIndex = 0
    private var currentLanguage = "sanskrit" // Track current language (sanskrit or hindi)
    private var currentMode = "word" // Track reading mode (word, sentence, fluent)
    private var isVarnaMode = false // Track if targets are single characters (varna practice)

    // Google SpeechRecognizer for Hindi
    private var speechRecognizer: SpeechRecognizer? = null
    private var recognizerIntent: Intent? = null
    private var lastRestartTime = 0L
    private val RESTART_DELAY_MS = 500L // Delay between restarts to avoid rapid cycling

    // Track if recording should resume after pause
    private var wasRecordingBeforePause = false

    // Throttle UI updates to reduce main thread load
    private var lastUiUpdateTime = 0L
    private val UI_UPDATE_INTERVAL_MS = 150L // Update UI max ~6 times per second (better for low-end devices)
    private var accumulatedText = ""

    // Buffer clearing on sustained silence
    private var lastSpeechTime = 0L
    private val SILENCE_CLEAR_DELAY_MS = 1000L // Clear buffer after 1 second of silence

    private val confusionPairs = mapOf(
        // Voiced/voiceless consonant confusion
        "ग" to listOf("व", "क"),
        "व" to listOf("ग", "ब"),
        "क" to listOf("ग", "ख"),
        "ख" to listOf("क"),
        "द" to listOf("त", "ड"),
        "त" to listOf("द", "ट"),
        "ड" to listOf("द", "ट"),
        "ट" to listOf("त", "ड"),
        "प" to listOf("ब", "फ"),
        "ब" to listOf("प", "व", "भ"),
        "फ" to listOf("प"),
        "भ" to listOf("ब"),

        // Sibilant confusion (श, ष, स)
        "श" to listOf("स", "ष"),
        "स" to listOf("श", "ष"),
        "ष" to listOf("स", "श"),

        // Nasal consonant confusion
        "न" to listOf("ं", "न्", "ण"),
        "ण" to listOf("न", "ं"),
        "ङ" to listOf("ं"),
        "ञ" to listOf("ं"),

        // Anusvara (ं) equivalences - context-dependent nasal
        "ं" to listOf("न", "म", "म्", "न्", "ण", "ङ", "ञ"),

        // Consonants with halant to anusvara
        "म" to listOf("ं", "म्"),
        "म्" to listOf("ं", "म"),
        "न्" to listOf("ं", "न"),

        // Visarga (ः) equivalences - often dropped or becomes स्/ह
        // Note: Visarga is removed during normalization, so these are for pre-normalization
        "ः" to listOf("", "स", "स्", "ह"),
        "स्" to listOf("ः", "स", ""),

        // Aspiration confusion
        "ह" to listOf("अ", ""),  // ह can be dropped or become अ
        "अ" to listOf("ह", "आ"),

        // Long/short vowel confusion
        "आ" to listOf("अ"),
        "ा" to listOf(""),
        "ि" to listOf("ी", ""),
        "ी" to listOf("ि", ""),
        "ु" to listOf("ू", ""),
        "ू" to listOf("ु", ""),
        "े" to listOf("ै", ""),
        "ै" to listOf("े"),
        "ो" to listOf("ौ", ""),
        "ौ" to listOf("ो"),
    )

    private val isSamsung: Boolean
        get() = android.os.Build.MANUFACTURER.equals("samsung", ignoreCase = true)

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)

        audioManager = getSystemService(AUDIO_SERVICE) as AudioManager

        // Initialize heavy components in background thread to avoid blocking UI
        inferenceExecutor.execute {
            initTinyAsr()
            if (!isTinyAsrReady) {
                initOnnx()
                initSandhi()  // ← INITIALIZE SANDHI PROCESSOR
            }
        }

        MethodChannel(flutterEngine!!.dartExecutor.binaryMessenger, METHOD_CHANNEL)
            .setMethodCallHandler { call, result ->
                when (call.method) {
                    "start" -> {
                        accumulatedText = ""
                        wordScores.clear()
                        resetTinyAsr()
                        startRecording()
                        result.success(null)
                    }
                    "stop" -> {
                        stopRecording()
                        result.success(null)
                    }
                    "setTargetWords" -> {
                        val words = call.argument<List<String>>("words")
                        val language = call.argument<String>("language") ?: "sanskrit"
                        val mode = call.argument<String>("mode") ?: "word"
                        if (words != null) {
                            setTargetWords(words, language, mode)
                            accumulatedText = ""
                            wordScores.clear()
                            resetTinyAsr()
                            currentWordIndex = 0
                            result.success(null)
                        } else {
                            result.error("INVALID_ARGS", "Words list is null", null)
                        }
                    }
                    "setCurrentWordIndex" -> {
                        val index = call.argument<Int>("index")
                        if (index != null) {
                            currentWordIndex = index
                            // Don't clear buffer - allow continuous sentence reading
                            Log.d("ASR", "📍 Current word index updated to: $index (buffer retained for sentence mode)")
                            result.success(null)
                        } else {
                            result.error("INVALID_ARGS", "Index is null", null)
                        }
                    }
                    "clearBuffer" -> {
                        // New method to manually clear buffer when needed (e.g., retry, new sentence)
                        accumulatedText = ""
                        wordScores.clear()
                        resetTinyAsr()
                        Log.d("ASR", "🧹 Buffer and scores cleared manually")
                        result.success(null)
                    }
                    else -> result.notImplemented()
                }
            }

        EventChannel(flutterEngine!!.dartExecutor.binaryMessenger, EVENT_CHANNEL)
            .setStreamHandler(object : EventChannel.StreamHandler {
                override fun onListen(args: Any?, sink: EventChannel.EventSink?) {
                    eventSink = sink
                    Log.d("ASR", "📡 EventChannel connected")
                }

                override fun onCancel(args: Any?) {
                    eventSink = null
                }
            })
    }

    private fun hasMicPermission(): Boolean {
        return ContextCompat.checkSelfPermission(
            this,
            Manifest.permission.RECORD_AUDIO
        ) == PackageManager.PERMISSION_GRANTED
    }

    private fun requestMicPermission() {
        ActivityCompat.requestPermissions(
            this,
            arrayOf(Manifest.permission.RECORD_AUDIO),
            PERMISSION_REQUEST_CODE
        )
    }

    override fun onRequestPermissionsResult(
        requestCode: Int,
        permissions: Array<out String>,
        grantResults: IntArray
    ) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)

        if (requestCode == PERMISSION_REQUEST_CODE) {
            if (grantResults.isNotEmpty() && grantResults[0] == PackageManager.PERMISSION_GRANTED) {
                Log.d("ASR", "✅ Microphone permission granted, starting recording")
                startRecording()
            } else {
                Log.e("ASR", "❌ Microphone permission denied")
                // Notify Flutter that permission was denied
                runOnUiThread {
                    eventSink?.success(
                        mapOf(
                            "error" to "PERMISSION_DENIED",
                            "message" to "Microphone permission is required to use read-along feature"
                        )
                    )
                }
            }
        }
    }

    // ============================================================================
    // TINYASR (SANSKRIT)
    // ============================================================================
    private fun initTinyAsr() {
        try {
            if (assets.list("models")?.contains(TINY_ASR_MODEL) != true) {
                Log.w("ASR", "⚠️ $TINY_ASR_MODEL is not in the assets, using the ONNX model")
                return
            }
            val version = packageManager.getPackageInfo(packageName, 0).lastUpdateTime.toString()
            val model = TinyAsr.unpack({ assets.open("models/$TINY_ASR_MODEL") }, noBackupFilesDir, "sanskrit.tzf", version)
            val vad = TinyAsr.unpack({ assets.open("models/$TINY_ASR_VAD") }, noBackupFilesDir, "silero_vad.onnx", version)
            tinyAsr = TinyAsr(model.path, vad.path, "sa")
            isTinyAsrReady = true
            Log.d("ASR", "✅ TinyASR ready (${tinyAsr?.fastCores} fast cores)")
        } catch (e: Throwable) {  // also UnsatisfiedLinkError: a processor type without our library
            Log.e("ASR", "❌ TinyASR init failed, using the ONNX model: ${e.message}", e)
        }
    }

    private fun resetTinyAsr() {
        val count = ++resetCount
        onInferenceThread {
            tinyAsr?.reset()
            textResetCount = count
        }
    }

    private fun onInferenceThread(action: () -> Unit) {
        if (inferenceExecutor.isShutdown) return
        inferenceExecutor.execute {
            try {
                action()
            } catch (e: Exception) {
                Log.e("ASR", "❌ TinyASR error: ${e.message}", e)
            }
        }
    }

    /** Sends the text heard so far; words are scored in Dart, the same on every platform. */
    private fun sendTinyAsrText(rms: Double) {
        val text = tinyAsr?.text ?: return
        val count = textResetCount
        if (LOG_BUFFER_DETAILS) Log.d("ASR", "🗣 Heard: '$text'")
        runOnUiThread {
            if (count == resetCount) eventSink?.success(mapOf("rms" to rms, "recognized" to text))
        }
    }

    private fun initOnnx() {
        Log.d("ASR", "🔧 Starting ONNX initialization...")
        try {
            Log.d("ASR", "  → Getting ORT environment...")
            env = OrtEnvironment.getEnvironment()

            Log.d("ASR", "  → Copying model files to cache...")
            val modelPath = copyAssetToCache("model_quantized.onnx")
            // val modelPath = copyAssetToCache("grapheme_ctc_android.onnx")
            Log.d("ASR", "  → Model path: $modelPath")
            // copyAssetToCache("grapheme_ctc_android.onnx.data")

            // The ONNX model internally references this filename
            // copyAssetToCache("grapheme_ctc_android.onnx.data", "wav2vec2_sanskrit_ctc.onnx.data")

            Log.d("ASR", "  → Creating ONNX session with NNAPI accelerator...")
            val sessionOptions = OrtSession.SessionOptions()

            // Try to use NNAPI (Android Neural Networks API) for hardware acceleration
            try {
                sessionOptions.addNnapi()
                Log.d("ASR", "  ✅ NNAPI execution provider added")
            } catch (e: Exception) {
                Log.w("ASR", "  ⚠️ NNAPI not available, falling back to CPU: ${e.message}")
            }

            session = env.createSession(modelPath, sessionOptions)
            Log.d("ASR", "  → Session created successfully")

            Log.d("ASR", "  → Loading vocabulary...")
            val vocabJson = assets
                .open("models/grapheme_vocab.json")
                .bufferedReader()
                .use { it.readText() }

            Log.d("ASR", "  → Creating decoder...")
            decoder = CTCGraphemeDecoder.fromJson(vocabJson)

            isOnnxInitialized = true
            Log.d("ASR", "✅ ONNX + Decoder initialized successfully!")
        } catch (e: Exception) {
            isOnnxInitialized = false
            Log.e("ASR", "❌ ONNX init failed: ${e.javaClass.simpleName}: ${e.message}")
            e.printStackTrace()
        }
    }

    // ============================================================================
    // SANDHI PROCESSOR INITIALIZATION
    // ============================================================================
    private fun initSandhi() {
        try {
            Log.d("ASR", "🔧 Initializing Sandhi Processor...")
            sandhiProcessor = SandhiProcessor(this)

            val stats = sandhiProcessor.getStats()
            Log.d("ASR", "✅ Sandhi Processor initialized!")
            Log.d("ASR", "   Total rules: ${stats["total_rules"]}")

        } catch (e: Exception) {
            Log.e("ASR", "❌ Sandhi init failed: ${e.message}")
            e.printStackTrace()
        }
    }

    // ============================================================================
    // GOOGLE SPEECH RECOGNIZER INITIALIZATION FOR HINDI
    // ============================================================================
    private fun initSpeechRecognizer() {
        if (speechRecognizer == null) {
            Log.d("ASR", "🔧 Initializing Google SpeechRecognizer for Hindi...")

            if (!SpeechRecognizer.isRecognitionAvailable(this)) {
                Log.e("ASR", "❌ Speech recognition not available on this device!")
                return
            }

            speechRecognizer = SpeechRecognizer.createSpeechRecognizer(this)
            recognizerIntent = Intent(RecognizerIntent.ACTION_RECOGNIZE_SPEECH).apply {
                putExtra(RecognizerIntent.EXTRA_LANGUAGE_MODEL, RecognizerIntent.LANGUAGE_MODEL_FREE_FORM)
                putExtra(RecognizerIntent.EXTRA_LANGUAGE, "hi-IN") // Hindi India
                putExtra(RecognizerIntent.EXTRA_PARTIAL_RESULTS, true)
                putExtra(RecognizerIntent.EXTRA_MAX_RESULTS, 5)
            }

            speechRecognizer?.setRecognitionListener(object : RecognitionListener {
                override fun onReadyForSpeech(params: Bundle?) {
                    if (LOG_BUFFER_DETAILS) {
                        Log.d("ASR", "🎤 SpeechRecognizer ready for speech")
                    }
                }

                override fun onBeginningOfSpeech() {
                    if (LOG_BUFFER_DETAILS) {
                        Log.d("ASR", "🗣 Speech detected")
                    }
                }

                override fun onRmsChanged(rmsdB: Float) {
                    val rms = Math.pow(10.0, rmsdB / 20.0) / 100.0
                    runOnUiThread {
                        eventSink?.success(
                            mapOf(
                                "rms" to rms,
                                "recognized" to "",
                                "scores" to emptyList<Double>()
                            )
                        )
                    }
                }

                override fun onBufferReceived(buffer: ByteArray?) {
                    // Not used
                }

                override fun onEndOfSpeech() {
                    if (LOG_BUFFER_DETAILS) {
                        Log.d("ASR", "🔇 End of speech")
                    }
                }

                override fun onError(error: Int) {
                    val errorMessage = when (error) {
                        SpeechRecognizer.ERROR_AUDIO -> "Audio recording error"
                        SpeechRecognizer.ERROR_CLIENT -> "Client side error"
                        SpeechRecognizer.ERROR_INSUFFICIENT_PERMISSIONS -> "Insufficient permissions"
                        SpeechRecognizer.ERROR_NETWORK -> "Network error"
                        SpeechRecognizer.ERROR_NETWORK_TIMEOUT -> "Network timeout"
                        SpeechRecognizer.ERROR_NO_MATCH -> "No speech match"
                        SpeechRecognizer.ERROR_RECOGNIZER_BUSY -> "Recognition service busy"
                        SpeechRecognizer.ERROR_SERVER -> "Server error"
                        SpeechRecognizer.ERROR_SPEECH_TIMEOUT -> "No speech input"
                        else -> "Unknown error: $error"
                    }

                    if (LOG_BUFFER_DETAILS) {
                        Log.d("ASR", "🔄 SpeechRecognizer: $errorMessage (code: $error)")
                    }

                    // Restart on errors, but with delay to avoid rapid cycling
                    // Don't restart on ERROR_NO_MATCH (7) - just means silence
                    if (isRecording && currentLanguage == "hindi" && error != SpeechRecognizer.ERROR_NO_MATCH) {
                        restartRecognizerWithDelay()
                    } else if (isRecording && error == SpeechRecognizer.ERROR_NO_MATCH) {
                        // For no match, restart with longer delay
                        restartRecognizerWithDelay()
                    }
                }

                override fun onResults(results: Bundle?) {
                    val matches = results?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                    if (matches != null && matches.isNotEmpty()) {
                        val recognized = matches[0]
                        if (LOG_BUFFER_DETAILS) {
                            Log.d("ASR", "🤖 Google recognized: '$recognized'")
                        }

                        // Process recognized text and calculate scores
                        processHindiRecognition(recognized)
                    }

                    // Restart recognition for continuous listening with delay
                    if (isRecording && currentLanguage == "hindi") {
                        restartRecognizerWithDelay()
                    }
                }

                override fun onPartialResults(partialResults: Bundle?) {
                    val matches = partialResults?.getStringArrayList(SpeechRecognizer.RESULTS_RECOGNITION)
                    if (matches != null && matches.isNotEmpty()) {
                        val recognized = matches[0]
                        if (LOG_BUFFER_DETAILS) {
                            Log.d("ASR", "🔄 Partial: '$recognized'")
                        }

                        // Process partial results for real-time feedback
                        processHindiRecognition(recognized)
                    }
                }

                override fun onEvent(eventType: Int, params: Bundle?) {
                    // Not used
                }
            })

            Log.d("ASR", "✅ Google SpeechRecognizer initialized for Hindi")
        }
    }

    private fun processHindiRecognition(recognized: String) {
        // Add recognized text to accumulated buffer
        accumulatedText += recognized.replace(Regex("\\s+"), "")

        // Keep buffer manageable
        if (accumulatedText.length > 80) {
            accumulatedText = accumulatedText.takeLast(80)
        }

        if (LOG_BUFFER_DETAILS) {
            Log.d("ASR", "📝 Hindi buffer: '$accumulatedText'")
        }

        // Words are scored in Dart (lib/services/word_sound_scorer.dart), the same on every platform
        runOnUiThread {
            eventSink?.success(
                mapOf(
                    "rms" to 0.01, // Fake RMS for Hindi mode
                    "recognized" to accumulatedText
                )
            )
        }
    }

    private fun restartRecognizerWithDelay() {
        if (!isRecording) return

        val currentTime = System.currentTimeMillis()
        val timeSinceLastRestart = currentTime - lastRestartTime

        if (timeSinceLastRestart < RESTART_DELAY_MS) {
            // Too soon, schedule restart after delay
            thread {
                Thread.sleep(RESTART_DELAY_MS - timeSinceLastRestart)
                if (isRecording && currentLanguage == "hindi") {
                    runOnUiThread {
                        if (isRecording) {
                             try {
                                speechRecognizer?.startListening(recognizerIntent)
                                lastRestartTime = System.currentTimeMillis()
                             } catch (e: Exception) {
                                 Log.e("ASR", "❌ Error restarting listener: ${e.message}")
                             }
                        }
                    }
                }
            }
        } else {
            // Enough time has passed, restart immediately
            if (isRecording) {
                 try {
                    speechRecognizer?.startListening(recognizerIntent)
                    lastRestartTime = currentTime
                 } catch (e: Exception) {
                     Log.e("ASR", "❌ Error restarting listener: ${e.message}")
                 }
            }
        }
    }

    private fun copyAssetToCache(assetName: String, outputName: String = assetName): String {
        val outFile = File(cacheDir, outputName)
        if (outFile.exists()) return outFile.absolutePath

        assets.open("models/$assetName").use { input ->
            outFile.outputStream().use { output ->
                input.copyTo(output)
            }
        }
        return outFile.absolutePath
    }

    private fun setTargetWords(words: List<String>, language: String, mode: String = "word") {
        targetWords = words
        currentLanguage = language
        currentMode = mode

        // Detect varna mode: if most targets are single characters (1-2 chars after normalization)
        // This enables word-by-word matching instead of sentence mode for varna practice
        val shortTargets = words.count { normalizeText(it).length <= 2 }
        isVarnaMode = shortTargets > words.size / 2  // More than half are short = varna mode

        Log.d("ASR", "🎯 Target words set: ${words.joinToString()} | Language: $language | VarnaMode: $isVarnaMode")

        // Initialize SpeechRecognizer for Hindi
        if (language == "hindi") {
            initSpeechRecognizer()
        }
    }

    private fun startRecording() {
        if (isRecording) {
            Log.w("ASR", "⚠️ Already recording!")
            return
        }

        // Check microphone permission before starting
        if (!hasMicPermission()) {
            Log.d("ASR", "🎤 Requesting microphone permission...")
            requestMicPermission()
            return // Will continue in onRequestPermissionsResult if granted
        }

        // For Hindi, use Google SpeechRecognizer
        if (currentLanguage == "hindi") {
            isRecording = true
            lastRestartTime = System.currentTimeMillis()
            Log.d("ASR", "🎙 Starting Google SpeechRecognizer for Hindi")
            speechRecognizer?.startListening(recognizerIntent)
            return
        }

        // For Sanskrit, use TinyASR, or the ONNX model if TinyASR is not there
        if (!isTinyAsrReady && !isOnnxInitialized) {
            Log.e("ASR", "❌ Cannot start recording: no speech model is ready!")
            return
        }

        try {
            val minBuf = AudioRecord.getMinBufferSize(
                SAMPLE_RATE,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT
            )

            // Use MIC instead of VOICE_RECOGNITION for better compatibility
            // VOICE_RECOGNITION can cause issues on some devices
            recorder = AudioRecord(
                MediaRecorder.AudioSource.MIC,
                SAMPLE_RATE,
                AudioFormat.CHANNEL_IN_MONO,
                AudioFormat.ENCODING_PCM_16BIT,
                minBuf * 4
            )

            if (recorder?.state != AudioRecord.STATE_INITIALIZED) {
                Log.e("ASR", "❌ AudioRecord not initialized!")
                recorder?.release()
                recorder = null
                return
            }

            // CRITICAL: Verify actual sample rate
            actualSampleRate = recorder?.sampleRate ?: SAMPLE_RATE
            if (actualSampleRate != SAMPLE_RATE) {
                Log.e("ASR", "❌ SAMPLE RATE MISMATCH!")
                Log.e("ASR", "   Expected: $SAMPLE_RATE Hz")
                Log.e("ASR", "   Got: $actualSampleRate Hz")
                Log.e("ASR", "   Will attempt resampling...")
            } else {
                Log.d("ASR", "✅ Sample rate verified: $actualSampleRate Hz")
            }

            if (isSamsung) {
                try {
                    val devices = audioManager.getDevices(AudioManager.GET_DEVICES_INPUTS)
                    for (d in devices) {
                        if (d.type == AudioDeviceInfo.TYPE_BUILTIN_MIC) {
                            recorder?.preferredDevice = d
                            break
                        }
                    }
                } catch (e: Exception) {
                    Log.e("ASR", "⚠️ Samsung mic routing failed: ${e.message}")
                }
            }

            try {
                // Enable audio effects for better quality
                if (NoiseSuppressor.isAvailable()) {
                    val ns = NoiseSuppressor.create(recorder!!.audioSessionId)
                    ns?.enabled = true
                    Log.d("ASR", "✅ NoiseSuppressor enabled")
                }
                // CRITICAL: Enable AGC for handling varying loudness levels
                if (AutomaticGainControl.isAvailable()) {
                    val agc = AutomaticGainControl.create(recorder!!.audioSessionId)
                    agc?.enabled = true
                    Log.d("ASR", "✅ AutomaticGainControl enabled (CRITICAL for quiet speech)")
                }
                if (AcousticEchoCanceler.isAvailable()) {
                    val aec = AcousticEchoCanceler.create(recorder!!.audioSessionId)
                    aec?.enabled = true
                    Log.d("ASR", "✅ AcousticEchoCanceler enabled")
                }
            } catch (e: Exception) {
                Log.w("ASR", "⚠️ Audio effects failed: ${e.message}")
            }

            recorder!!.startRecording()
            isRecording = true

            // Reset buffer state
            accumulatedText = ""
            lastSpeechTime = System.currentTimeMillis()

            Log.d("ASR", "🎙 Recording started")

            recordingThread = thread(start = true) {
                processAudio()
            }

        } catch (e: Exception) {
            Log.e("ASR", "❌ Recording failed: ${e.message}", e)
            isRecording = false
            recorder?.release()
            recorder = null
        }
    }

    private fun processAudio() {
        val shortBuf = ShortArray(BUFFER_SIZE)
        val audioBuf = ArrayList<Float>(SAMPLE_RATE * 2)

        while (isRecording) {
            try {
                val read = recorder?.read(shortBuf, 0, shortBuf.size) ?: 0

                if (read <= 0) {
                    Thread.sleep(10)
                    continue
                }

                var sum = 0.0
                var rawSum = 0.0  // Track raw audio before gain

                // Optimized loop - pre-emphasis disabled for better quiet speech detection
                for (i in 0 until read) {
                    val raw = shortBuf[i] / 32768f
                    rawSum += raw * raw

                    // Apply moderate gain (AGC handles most of the work now)
                    val f = (raw * AUDIO_GAIN.toFloat()).coerceIn(-1f, 1f)
                    // TinyASR was trained on, and gets, the sound as recorded
                    audioBuf.add(if (isTinyAsrReady) raw else f)
                    sum += f * f
                }

                val rawRms = sqrt(rawSum / read)
                val amplifiedRms = sqrt(sum / read)
                val smoothedRms = smoothRms(amplifiedRms)

                // Log audio details for debugging
                if (LOG_AUDIO_DETAILS && rawRms > 0.001) {
                    Log.d("ASR_AUDIO", "🎤 RAW_RMS: ${"%.4f".format(rawRms)} | " +
                                    "AMPLIFIED_RMS: ${"%.4f".format(amplifiedRms)} | " +
                                    "SMOOTHED_RMS: ${"%.4f".format(smoothedRms)} | " +
                                    "THRESHOLD: ${"%.4f".format(SPEECH_THRESHOLD)} | " +
                                    "IS_SPEECH: ${smoothedRms > SPEECH_THRESHOLD}")
                }

                val rms = smoothedRms

                // Throttle RMS-only updates to reduce main thread load
                val currentTime = System.currentTimeMillis()
                val shouldSendRmsUpdate = (currentTime - lastUiUpdateTime) >= UI_UPDATE_INTERVAL_MS

                if (shouldSendRmsUpdate) {
                    lastUiUpdateTime = currentTime
                    runOnUiThread {
                        eventSink?.success(
                            mapOf(
                                "rms" to rms,
                                "recognized" to "",
                                "scores" to emptyList<Double>()
                            )
                        )
                    }
                }

                if (isTinyAsrReady) {
                    if (audioBuf.size >= actualSampleRate / 10) {
                        val recorded = audioBuf.toFloatArray()
                        audioBuf.clear()
                        val pcm = if (actualSampleRate != SAMPLE_RATE) resample(recorded, actualSampleRate, SAMPLE_RATE) else recorded
                        val count = resetCount
                        // On a slow phone audio may wait here; what was said before a reset is no longer needed
                        onInferenceThread { if (count == resetCount && tinyAsr?.push(pcm) == true) sendTinyAsrText(rms) }
                    }
                } else if (audioBuf.size >= actualSampleRate) {
                    // Take 1 second of audio at actual sample rate
                    val chunk = audioBuf.take(actualSampleRate).toFloatArray()
                    audioBuf.clear()

                    // Calculate statistics of audio chunk before processing
                    val chunkRms = sqrt(chunk.map { it * it }.average())
                    val chunkMax = chunk.maxOrNull() ?: 0f
                    val chunkMin = chunk.minOrNull() ?: 0f

                    if (LOG_AUDIO_DETAILS) {
                        Log.d("ASR_AUDIO", "📊 CHUNK_STATS: size=${chunk.size} | " +
                                          "RMS=${"%.4f".format(chunkRms)} | " +
                                          "MAX=${"%.4f".format(chunkMax)} | " +
                                          "MIN=${"%.4f".format(chunkMin)}")
                    }

                    // Resample to model's expected 16kHz if needed
                    val resampled = if (actualSampleRate != SAMPLE_RATE) {
                        resample(chunk, actualSampleRate, SAMPLE_RATE)
                    } else {
                        chunk
                    }

                    // Run ONNX inference in background executor to avoid blocking audio thread
                    val currentRms = rms
                    inferenceExecutor.submit {
                        runOnnx(resampled, currentRms)
                    }
                }

            } catch (e: Exception) {
                Log.e("ASR", "❌ Audio error: ${e.message}", e)
                Thread.sleep(100)
            }
        }
    }

    override fun onPause() {
        super.onPause()
        // Save recording state and stop when app goes to background
        wasRecordingBeforePause = isRecording
        if (isRecording) {
            stopRecording()
            Log.d("ASR", "📴 App paused, stopped recording (will resume: $wasRecordingBeforePause)")
        }
    }

    override fun onResume() {
        super.onResume()
        Log.d("ASR", "📱 App resumed (should resume recording: $wasRecordingBeforePause)")

        // Resume recording if it was active before pause
        if (wasRecordingBeforePause && targetWords.isNotEmpty()) {
            wasRecordingBeforePause = false
            startRecording()
            Log.d("ASR", "▶️ Resumed recording")
        }
    }

    override fun onDestroy() {
        super.onDestroy()
        stopRecording()
        onInferenceThread {
            isTinyAsrReady = false
            tinyAsr?.close()
            tinyAsr = null
        }
        // Shutdown executor to prevent resource leaks
        inferenceExecutor.shutdown()
        // Cleanup SpeechRecognizer
        speechRecognizer?.destroy()
        speechRecognizer = null
    }

    private fun stopRecording() {
        isRecording = false

        // Stop Google SpeechRecognizer if using Hindi
        if (currentLanguage == "hindi") {
            speechRecognizer?.stopListening()
            Log.d("ASR", "🧹 Google SpeechRecognizer stopped")
            return
        }

        // Stop AudioRecord for Sanskrit
        recordingThread?.join(1000)

        try {
            recorder?.stop()
        } catch (e: Exception) {
            Log.e("ASR", "⚠️ Stop error: ${e.message}")
        }

        recorder?.release()
        recorder = null
        recordingThread = null
        if (isTinyAsrReady) onInferenceThread { if (tinyAsr?.finish() == true) sendTinyAsrText(0.0) }

        Log.d("ASR", "🧹 Recording stopped")
    }

    private fun runOnnx(audio: FloatArray, rms: Double) {
        if (!isOnnxInitialized) {
            Log.e("ASR", "❌ Cannot run inference: ONNX not initialized!")
            return
        }

        try {
            val tensor = OnnxTensor.createTensor(
                env,
                FloatBuffer.wrap(audio),
                longArrayOf(1, audio.size.toLong())
            )

            val inputName = session.getInputNames().first()
            val results = session.run(mapOf(inputName to tensor))

            @Suppress("UNCHECKED_CAST")
            val logits = (results[0].value as Array<Array<FloatArray>>)[0]

            val recognized = decoder.decode(logits).trim()

            // Log what the model heard from the microphone (only if logging enabled)
            if (LOG_BUFFER_DETAILS && recognized.isNotEmpty()) {
                Log.d("ASR_MODEL", "🤖 MODEL_OUTPUT: '$recognized' | RMS: ${"%.4f".format(rms)}")
            }

            // ============================================================================
            // SANDHI PROCESSING - Only process if we have speech and actual text
            // Skip sandhi processing during silence to save CPU on low-end devices
            // Also SKIP in Varna Mode - we want to match individual sound units, not merge them
            // ============================================================================
            val processedText = if (recognized.isNotEmpty() && rms > SPEECH_THRESHOLD && ::sandhiProcessor.isInitialized && !isVarnaMode) {
                val sandhiProcessed = sandhiProcessor.processSandhi(recognized, targetWords)
                if (LOG_BUFFER_DETAILS && sandhiProcessed != recognized) {
                    Log.d("ASR", "🔄 Sandhi: '$recognized' → '$sandhiProcessed'")
                }
                sandhiProcessed
            } else {
                recognized
            }

            // Only accumulate if there's actual speech (RMS above threshold)
            val currentTime = System.currentTimeMillis()
            if (rms > SPEECH_THRESHOLD) {
                lastSpeechTime = currentTime
                if (processedText.isNotEmpty() && processedText != " ") {
                    // Remove ALL spaces before adding to buffer to prevent word fragmentation
                    // This fixes: "गुरु हु पाठ य ती" → "गुरुहपाठयती"
                    val cleanedText = processedText.replace(Regex("\\s+"), "")
                    accumulatedText += cleanedText
                    // SENTENCE MODE: Keep moderate buffer for sentence reading (80 chars)
                    // Reduced from 150 to prevent garbage buildup that causes length ratio failures
                    // 80 chars is enough for 3-4 words while keeping the buffer clean
                    if (accumulatedText.length > 80) {
                        accumulatedText = accumulatedText.takeLast(80)
                        if (LOG_BUFFER_DETAILS) {
                            Log.d("ASR", "🔄 Buffer trimmed to 80 chars: '$accumulatedText'")
                        }
                    }
                }
                if (LOG_BUFFER_DETAILS) {
                    Log.d("ASR", "🗣 Fragment: '$processedText' || Recognized: '$recognized' | Acc: '$accumulatedText'")
                }
            } else {
                if (LOG_BUFFER_DETAILS) {
                    Log.d("ASR", "🔇 Silence (RMS: ${"%.4f".format(rms)})")
                }
                // Clear buffer after sustained silence to prevent garbage buildup
                if (accumulatedText.isNotEmpty() && (currentTime - lastSpeechTime) > SILENCE_CLEAR_DELAY_MS) {
                    if (LOG_BUFFER_DETAILS) {
                        Log.d("ASR", "🧹 Clearing buffer after ${currentTime - lastSpeechTime}ms of silence")
                    }
                    accumulatedText = ""
                }
            }

            // Words are scored in Dart (lib/services/word_sound_scorer.dart), the same on every platform
            runOnUiThread {
                eventSink?.success(
                    mapOf(
                        "rms" to rms,
                        "recognized" to accumulatedText
                    )
                )
            }

            tensor.close()
            results.close()

        } catch (e: Exception) {
            Log.e("ASR", "❌ ONNX error: ${e.message}", e)
        }
    }

    private fun calculateScores(accumulated: String): FloatArray {
        if (targetWords.isEmpty()) return FloatArray(0)

        val scores = FloatArray(targetWords.size) { 0.0f }
        val accNorm = normalizeText(accumulated).lowercase()

        if (LOG_BUFFER_DETAILS) {
            Log.d("ASR", "🔍 Targets: ${targetWords.joinToString()} | Acc: '$accNorm' | CurrentIdx: $currentWordIndex")
        }

        // Skip if garbage (too short/long or too many repeats)
        if (accNorm.length < 2 || accNorm.length > 60 || hasExcessiveRepeats(accNorm)) {
            if (LOG_BUFFER_DETAILS) {
                Log.d("ASR", "⚠️ Skipping garbage input (len=${accNorm.length})")
            }
            // Return existing scores, don't update with zeros
            return FloatArray(targetWords.size) { i -> wordScores[i] ?: 0.0f }
        }

        // ============================================================================
        // SANDHI-ENHANCED MATCHING
        // Try matching with sandhi variations of accumulated text
        // ============================================================================
        val accVariations = if (::sandhiProcessor.isInitialized) {
            sandhiProcessor.getSandhiVariations(accumulated).map { normalizeText(it).lowercase() }
        } else {
            listOf(accNorm)
        }

        if (LOG_BUFFER_DETAILS && accVariations.size > 1) {
            Log.d("ASR", "🔄 Testing ${accVariations.size} sandhi variations")
        }

        // Determine matching window based on mode
        // VARNA MODE: Only check current word (single varna matching)
        // SENTENCE MODE: Check current word + next 2 words (3-word window)
        val windowStart = currentWordIndex
        val windowEnd = when {
            isVarnaMode -> minOf(currentWordIndex + 1, targetWords.size)  // Only current target
            currentMode == "fluent" -> minOf(currentWordIndex + 6, targetWords.size) // 6-word lookahead for fluent
            else -> minOf(currentWordIndex + 3, targetWords.size)  // 3-word lookahead for sentence
        }

        if (LOG_BUFFER_DETAILS) {
            val modeLabel = when {
                isVarnaMode -> "VARNA MODE"
                currentMode == "fluent" -> "FLUENT MODE"
                else -> "SENTENCE MODE"
            }
            Log.d("ASR", "🔍 $modeLabel: Checking words[$windowStart..$windowEnd)")
        }

        // BUG FIX: When currentWordIndex reaches targetWords.size, the window is empty
        // In this case, just return existing scores - all words have been processed
        if (windowStart >= targetWords.size) {
            if (LOG_BUFFER_DETAILS) {
                Log.d("ASR", "📊 All words processed (currentIdx=$currentWordIndex >= total=${targetWords.size}), returning existing scores")
            }
            // Return preserved scores for all words
            for (i in targetWords.indices) {
                scores[i] = wordScores[i] ?: 0.0f
            }
            return scores
        }

        for (i in windowStart until windowEnd) {
            val target = normalizeText(targetWords[i]).lowercase()
            val existingScore = wordScores[i] ?: 0.0f

            if (LOG_AUDIO_DETAILS) {
                Log.d("ASR", "\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
                Log.d("ASR", "🔍 WORD[$i]: '${targetWords[i]}' → normalized: '$target' (${target.length} chars)")
                Log.d("ASR", "   Buffer: '$accNorm' (${accNorm.length} chars)")
            }

            var newScore = 0.0f
            var matchMethod = ""

            // For very short words (1-2 chars after normalization), require stricter matching
            val isVeryShort = target.length <= 2

            // Require minimum buffer length for very short words to avoid noise matches
            // VARNA MODE: Allow single char buffer to match single char target
            val minBufferLength = when {
                isVarnaMode && target.length <= 1 -> 1   // Varna mode: allow 1 char buffer for 1 char target
                isVarnaMode && target.length <= 2 -> 1   // Varna mode: allow 1 char buffer for 2 char target
                target.length <= 1 -> 2   // Sentence mode: Need at least 2 chars in buffer for single char match
                target.length <= 2 -> 2   // Allow 2 chars in buffer for 2 char match (relaxed for words like सः)
                else -> 2                  // Default minimum
            }

            if (accNorm.length < minBufferLength) {
                if (LOG_AUDIO_DETAILS) {
                    Log.d("ASR", "   ⏭ Buffer too short (${accNorm.length} < $minBufferLength), skipping match")
                }
                scores[i] = existingScore
                continue
            }

            // Try matching against all sandhi variations
            for (variation in accVariations) {
                // Method 1: Exact substring match with context-aware validation
                val containsTarget = variation.contains(target)

                // Debug: Log contains check result for current word
                if (LOG_BUFFER_DETAILS && i == currentWordIndex) {
                    Log.d("ASR", "   🔎 Contains check: '$target' in '${variation.takeLast(30)}...' = $containsTarget")
                }

                if (containsTarget) {
                    val lengthRatio = target.length.toFloat() / variation.length
                    if (LOG_AUDIO_DETAILS) {
                        Log.d("ASR", "   ✓ Exact match found in variation! Length ratio: ${"%.2f".format(lengthRatio)}")
                    }

                    // For exact matches, use more lenient ratio check
                    // The key insight: if the word is exactly present as a substring,
                    // it's likely correct even if buried in a long buffer
                    // VARNA MODE: Use very lenient ratios for single characters
                    val minRatio = when {
                        isVarnaMode && target.length <= 1 -> 0.03f  // Varna mode: single char very lenient (1/30)
                        isVarnaMode && target.length <= 2 -> 0.03f  // Varna mode: 2 chars very lenient
                        target.length <= 1 -> 0.50f  // Sentence mode: Single char needs 50% ratio
                        target.length <= 2 -> 0.04f  // 2 chars: very lenient (2/50 = 0.04)
                        target.length <= 4 -> 0.05f  // Short words: very lenient (4/80 = 0.05)
                        target.length <= 6 -> 0.05f  // Medium words: very lenient (6/120 = 0.05)
                        else -> 0.06f                // Longer words: very lenient (allows up to 150 char buffer)
                    }

                    if (lengthRatio >= minRatio) {
                        newScore = maxOf(newScore, 1.0f)
                        matchMethod = "exact (sandhi-aware)"
                        if (LOG_BUFFER_DETAILS) {
                            Log.d("ASR", "   ✓ MATCHED '${targetWords[i]}' (target: '$target') in buffer! Ratio: ${"%.3f".format(lengthRatio)} >= ${"%.3f".format(minRatio)}")
                        }
                        break  // Found exact match, no need to check other variations
                    } else {
                        if (LOG_BUFFER_DETAILS) {
                            Log.d("ASR", "   ⚠️  '${targetWords[i]}' (target: '$target') FOUND but REJECTED: ratio ${"%.3f".format(lengthRatio)} < ${"%.3f".format(minRatio)} | Buffer len: ${variation.length}, Target len: ${target.length}")
                        }
                    }
                }
            }

            // Method 2: Phonetic similarity using sliding window
            if (newScore < 0.7f && !isVeryShort) {
                // For very short words, skip phonetic matching to avoid false positives
                val phonScore = findBestPhoneticMatch(target, accNorm)
                if (phonScore > newScore) {
                    newScore = phonScore
                    matchMethod = "phonetic"
                }
            }

            // Method 3: Fuzzy subsequence matching (ONLY for 3-4 character words)
            // Disabled for 1-2 character words to prevent false positives
            if (newScore < 0.7f && target.length in 3..4) {
                val subseqScore = subsequenceMatch(target, accNorm)
                if (subseqScore > newScore) {
                    newScore = subseqScore
                    matchMethod = "subsequence"
                    if (LOG_AUDIO_DETAILS) {
                        Log.d("ASR", "   🔤 Subsequence match: score=${"%.2f".format(subseqScore)}")
                    }
                }
            }

            // Update score (keep best)
            scores[i] = maxOf(newScore, existingScore)
            val scoreChanged = scores[i] > existingScore

            if (LOG_AUDIO_DETAILS) {
                if (newScore >= 0.7f) {
                    Log.d("ASR", "✅ MATCHED via $matchMethod | Score: ${"%.0f".format(newScore * 100)}%")
                } else if (newScore > 0.0f) {
                    Log.d("ASR", "⚠️  PARTIAL | Score: ${"%.0f".format(newScore * 100)}% (threshold: 70%)")
                } else {
                    Log.d("ASR", "❌ NO MATCH | Score: 0%")
                }

                if (scoreChanged) {
                    wordScores[i] = scores[i]
                    Log.d("ASR", "   📊 Overall score: ${"%.0f".format(existingScore * 100)}% → ${"%.0f".format(scores[i] * 100)}%")
                } else if (existingScore > 0.0f) {
                    Log.d("ASR", "   📊 Overall score unchanged: ${"%.0f".format(existingScore * 100)}%")
                }
            }

            // SENTENCE MODE: Don't auto-clear buffer after matches
            // This allows continuous sentence reading - buffer is only cleared via:
            // 1. Sustained silence (SILENCE_CLEAR_DELAY_MS)
            // 2. Manual clearBuffer() call from Flutter
            // 3. New sentence via setTargetWords()

            // Update word scores map
            if (scoreChanged) {
                wordScores[i] = scores[i]
            }
        }

        // Preserve scores for all words from previous evaluations
        for (i in targetWords.indices) {
            if (scores[i] == 0.0f) {
                scores[i] = wordScores[i] ?: 0.0f
            }
        }

        // Show final scores summary (only if logging enabled)
        if (LOG_AUDIO_DETAILS) {
            val scoresSummary = scores.mapIndexed { idx, score ->
                val percentage = "%.0f".format(score * 100)
                "[$idx:$percentage%]"
            }.joinToString(" ")
            Log.d("ASR", "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━")
            Log.d("ASR", "📊 ALL SCORES: $scoresSummary")
            Log.d("ASR", "━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n")
        }

        return scores
    }

    /**
     * Find best phonetic match using sliding window and edit distance
     */
    private fun findBestPhoneticMatch(target: String, accumulated: String): Float {
        if (accumulated.length < target.length) return 0.0f

        val targetChars = target.toList()
        var bestScore = 0.0f
        var bestWindow = ""
        var bestPosition = 0

        // Sliding window: try all possible positions
        val windowSize = minOf(target.length + 3, accumulated.length)  // Allow some extra chars
        for (start in 0..(accumulated.length - target.length)) {
            val end = minOf(start + windowSize, accumulated.length)
            val window = accumulated.substring(start, end)

            // Calculate phonetic similarity
            val similarity = phoneticSimilarity(target, window)
            if (similarity > bestScore) {
                bestScore = similarity
                bestWindow = window
                bestPosition = start
            }
        }

        if (LOG_AUDIO_DETAILS && bestScore > 0.0f) {
            Log.d("ASR", "   📱 Phonetic: '$bestWindow' @ pos $bestPosition → ${"%.0f".format(bestScore * 100)}%")

            // Show character-by-character comparison for debugging
            if (bestScore < 0.7f && bestScore > 0.2f) {
                showCharacterComparison(target, bestWindow)
            }
        }

        return bestScore
    }

    /**
     * Show detailed character-by-character comparison for debugging
     */
    private fun showCharacterComparison(target: String, window: String) {
        val comparison = StringBuilder()
        comparison.append("      Char compare: ")

        val maxLen = maxOf(target.length, window.length)
        for (i in 0 until maxLen) {
            val tChar = if (i < target.length) target[i].toString() else "_"
            val wChar = if (i < window.length) window[i].toString() else "_"

            val symbol = when {
                tChar == wChar -> "✓"
                arePhoneticallySimilar(tChar, wChar) -> "~"
                else -> "✗"
            }
            comparison.append("[$tChar:$wChar$symbol] ")
        }

        Log.d("ASR", comparison.toString())
    }

    /**
     * Calculate phonetic similarity between two strings using edit distance with phonetic weights
     */
    private fun phoneticSimilarity(s1: String, s2: String): Float {
        val len1 = s1.length
        val len2 = s2.length

        if (len1 == 0) return if (len2 == 0) 1.0f else 0.0f
        if (len2 == 0) return 0.0f

        // Dynamic programming table for edit distance
        val dp = Array(len1 + 1) { IntArray(len2 + 1) }

        // Initialize
        for (i in 0..len1) dp[i][0] = i
        for (j in 0..len2) dp[0][j] = j

        // Fill table with phonetic weights
        for (i in 1..len1) {
            for (j in 1..len2) {
                val char1 = s1[i - 1].toString()
                val char2 = s2[j - 1].toString()

                val cost = if (char1 == char2) {
                    0  // Exact match
                } else if (arePhoneticallySimilar(char1, char2)) {
                    1  // Phonetically similar (reduced cost)
                } else {
                    2  // Different
                }

                dp[i][j] = minOf(
                    dp[i - 1][j] + 2,      // deletion
                    dp[i][j - 1] + 2,      // insertion
                    dp[i - 1][j - 1] + cost // substitution
                )
            }
        }

        val editDistance = dp[len1][len2]
        val maxLen = maxOf(len1, len2)

        // Convert edit distance to similarity score (0.0 to 1.0)
        val similarity = 1.0f - (editDistance.toFloat() / (maxLen * 2))
        return maxOf(0.0f, similarity)
    }

    /**
     * Check if two characters are phonetically similar using confusion pairs
     */
    private fun arePhoneticallySimilar(c1: String, c2: String): Boolean {
        if (c1 == c2) return true

        // Check confusion pairs in both directions
        val similar1 = confusionPairs[c1]?.contains(c2) ?: false
        val similar2 = confusionPairs[c2]?.contains(c1) ?: false

        return similar1 || similar2
    }

    /**
     * Subsequence matching for short words (e.g., गजः, रामः)
     * Checks if target characters appear in order in accumulated
     * Only used for 3-4 character words to avoid false positives
     */
    private fun subsequenceMatch(target: String, accumulated: String): Float {
        var targetIdx = 0
        var matchedChars = 0
        var exactMatches = 0

        for (char in accumulated) {
            if (targetIdx < target.length) {
                val targetChar = target[targetIdx].toString()
                val accChar = char.toString()

                if (targetChar == accChar) {
                    matchedChars++
                    exactMatches++
                    targetIdx++
                } else if (arePhoneticallySimilar(targetChar, accChar)) {
                    matchedChars++
                    targetIdx++
                }
            }
        }

        val score = matchedChars.toFloat() / target.length
        val exactRatio = exactMatches.toFloat() / target.length

        // Stricter requirements: need 80% overall match AND at least 50% exact matches
        return if (score >= 0.80f && exactRatio >= 0.5f) score else 0.0f
    }

    private fun normalizeText(text: String): String {
        val original = text
        // CRITICAL: Apply Unicode NFC normalization first to ensure consistent character encoding
        // This fixes issues where the same visual character can be encoded differently
        // Example: "रु" can be encoded as "र + ु" or "रु" (combined form)
        var normalized = Normalizer.normalize(text, Normalizer.Form.NFC)
            .replace(Regex("[\\s,।॥\\|०-९0-9]+"), "")  // Remove spaces, punctuation, digits
            .replace("॑", "")  // Vedic accents
            .replace("॒", "")
            .replace("\u200D", "")  // Zero-width joiner
            .replace("\u200C", "")  // Zero-width non-joiner

        // Normalize vowel variations (model confuses these)
        normalized = normalized
            .replace("ी", "ि")  // Long i → short i
            .replace("ू", "ु")  // Long u → short u
            .replace("े", "ा")  // e → aa (fallback)
            .replace("ै", "ा")  // ai → aa (fallback)
            .replace("ो", "ा")  // o → aa (fallback)
            .replace("ौ", "ा")  // au → aa (fallback)

        // IMPORTANT: Normalize nasal conjuncts to anusvara for better matching
        // Examples: सन्ति → संति, शान्तिः → शांतिः
        // This handles cases where ASR outputs anusvara but target has conjunct
        val consonants = "[कखगघङचछजझञटठडढणतथदधनपफबभमयरलवशषसह]"
        normalized = normalized
            .replace(Regex("म्(?=$consonants)"), "ं")  // म् + consonant → ं + consonant (e.g., सम्पूर्ण → संपूरण)
            .replace(Regex("न्(?=$consonants)"), "ं")  // न् + consonant → ं + consonant (e.g., सन्ति → संति)
            .replace(Regex("ण्(?=$consonants)"), "ं")  // ण् + consonant → ं + consonant
            .replace(Regex("ङ्(?=$consonants)"), "ं")  // ङ् + consonant → ं + consonant
            .replace(Regex("ञ्(?=$consonants)"), "ं")  // ञ् + consonant → ं + consonant
            // Also handle word-ending nasals
            .replace(Regex("म्(?!$consonants)"), "ं")  // म् at end → ं
            .replace(Regex("न्(?!$consonants)"), "ं")  // न् at end → ं
            .replace(Regex("ण्(?!$consonants)"), "ं")  // ण् at end → ं
            .replace(Regex("ङ्(?!$consonants)"), "ं")  // ङ् at end → ं
            .replace(Regex("ञ्(?!$consonants)"), "ं")  // ञ् at end → ं

        // CRITICAL: Remove ALL other halants (virama) when not followed by consonants
        // This allows "एतत" (ASR without halant) to match "एतत्" (target with halant)
        // Preserves conjuncts like "त्त", "क्त", etc. which have consonant after halant
        normalized = normalized.replace(Regex("्(?!$consonants)"), "")  // Remove halant not before consonant

        // Normalize visarga - Convert to ह for better matching
        // Visarga often becomes ह in sandhi, so this helps matching
        // Example: सः → सह (matches with ASR output)
        normalized = normalized
            .replace("ः", "ह")  // Visarga → ह (common sandhi transformation)

        // Normalize dental/retroflex variations (often confused in ASR)
        normalized = normalized
            .replace("ट", "त")  // Retroflex → dental
            .replace("ड", "द")  // Retroflex → dental
            .replace("ण", "न")  // Retroflex → dental

        return normalized.trim()
    }

    private fun hasExcessiveRepeats(text: String): Boolean {
        if (text.length < 8) return false

        // Check for CONSECUTIVE repeating patterns (not total occurrences)
        // This prevents false positives for words like "अयोध्यायाः" which naturally have repeated characters

        // Check for consecutive single characters (e.g., "ंंंंं")
        var maxConsecutive = 1
        var currentConsecutive = 1
        for (i in 1 until text.length) {
            if (text[i] == text[i - 1]) {
                currentConsecutive++
                maxConsecutive = maxOf(maxConsecutive, currentConsecutive)
            } else {
                currentConsecutive = 1
            }
        }

        // Reject if single char repeats 5+ times consecutively
        if (maxConsecutive >= 5) {
            if (LOG_AUDIO_DETAILS) {
                Log.d("ASR", "⚠️ Excessive consecutive repeats: ${maxConsecutive}x")
            }
            return true
        }

        // Check for alternating 2-char patterns (e.g., "ािािािािाि")
        for (patternLen in 2..3) {
            for (i in 0..(text.length - patternLen * 4)) {  // Need at least 4 repeats
                val pattern = text.substring(i, i + patternLen)
                var consecutive = 0
                var pos = i

                // Count consecutive occurrences of pattern
                while (pos + patternLen <= text.length &&
                       text.substring(pos, pos + patternLen) == pattern) {
                    consecutive++
                    pos += patternLen
                }

                // Reject if 2-3 char pattern repeats 5+ times consecutively
                if (consecutive >= 5) {
                    if (LOG_AUDIO_DETAILS) {
                        Log.d("ASR", "⚠️ Excessive consecutive pattern: '$pattern' x$consecutive")
                    }
                    return true
                }
            }
        }

        return false
    }

    /**
     * Simple linear resampling if device sample rate != model sample rate
     */
    private fun resample(input: FloatArray, fromRate: Int, toRate: Int): FloatArray {
        if (fromRate == toRate) return input

        val ratio = fromRate.toDouble() / toRate.toDouble()
        val outputSize = (input.size / ratio).toInt()
        val output = FloatArray(outputSize)

        for (i in output.indices) {
            val srcIndex = i * ratio
            val idx = srcIndex.toInt()

            if (idx + 1 < input.size) {
                // Linear interpolation
                val frac = srcIndex - idx
                output[i] = (input[idx] * (1 - frac) + input[idx + 1] * frac).toFloat()
            } else if (idx < input.size) {
                output[i] = input[idx]
            }
        }

        return output
    }
}