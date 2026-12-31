import Foundation
import Flutter
import AVFoundation
import Speech
import onnxruntime_objc

class StreamingASR: NSObject, FlutterStreamHandler {
    private var eventSink: FlutterEventSink?
    private var methodChannel: FlutterMethodChannel?

    // Audio Engine
    private let audioEngine = AVAudioEngine()
    private let mixer = AVAudioMixerNode() // Mixer to handle format conversion
    private let nativeSampleRate: Double = 16000.0
    private var isRecording = false

    // ONNX
    private var ortEnv: ORTEnv?
    private var ortSession: ORTSession?
    private var decoder: CTCGraphemeDecoder?
    private var sandhiProcessor: SandhiProcessor?
    private let inferenceQueue = DispatchQueue(label: "com.readstory.inference")

    // Sanskrit recogniser. When its files are not in the app, the ONNX model above is used instead.
    private lazy var tinyAsr = TinyAsr(language: "sa") { [weak self] text, rms in
        self?.eventSink?(["rms": rms, "recognized": text])
    }

    // Buffers and State
    private var accumulatedText = ""
    private var buffer = [Float]()
    private var currentRMS: Float = 0.0
    private var smoothedRMS: Float = 0.0

    // Scoring
    private var targetWords: [String] = []
    private var wordScores = [Int: Float]()
    private var currentWordIndex = 0
    private var currentLanguage = "sanskrit"
    private var currentMode = "word"

    // Speech Framework (Hindi)
    private let speechRecognizer = SFSpeechRecognizer(locale: Locale(identifier: "hi-IN"))
    private var recognitionRequest: SFSpeechAudioBufferRecognitionRequest?
    private var recognitionTask: SFSpeechRecognitionTask?

    // Constants
    private let SPECIFIED_SAMPLE_RATE = 16000
    private let BUFFER_SIZE = 1024
    private let SPEECH_THRESHOLD: Float = 0.002
    private let AUDIO_GAIN: Float = 3.0

    // Timing
    private var lastUiUpdateTime: TimeInterval = 0
    private let UI_UPDATE_INTERVAL: TimeInterval = 0.15
    private var lastSpeechTime: TimeInterval = 0
    private let SILENCE_CLEAR_DELAY: TimeInterval = 1.0

    override init() {
        super.init()
        setupLifecycleObservers()
        let tinyAsr = self.tinyAsr  // created here, before other threads use it

        // Initialize heavy components in background to avoid blocking main thread (blank screen fix)
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            if Self.loadTinyAsr(tinyAsr) { return }
            self?.initOnnx()
            self?.sandhiProcessor = SandhiProcessor()
        }
    }

    deinit {
        NotificationCenter.default.removeObserver(self)
    }

    private func setupLifecycleObservers() {
        NotificationCenter.default.addObserver(self, selector: #selector(handleBackgrounding), name: UIApplication.didEnterBackgroundNotification, object: nil)
        NotificationCenter.default.addObserver(self, selector: #selector(handleForegrounding), name: UIApplication.willEnterForegroundNotification, object: nil)
    }

    // Lifecycle State
    private var wasRecordingBeforePause = false

    @objc private func handleBackgrounding() {
        wasRecordingBeforePause = isRecording
        if isRecording {
            print("ASR: 📴 App backgrounded, stopping recording (will resume: \(wasRecordingBeforePause))")
            stopRecording()
        }
    }

    @objc private func handleForegrounding() {
        print("ASR: 📱 App foregrounded (should resume: \(wasRecordingBeforePause))")
        if wasRecordingBeforePause && !targetWords.isEmpty {
            wasRecordingBeforePause = false
            print("ASR: ▶️ Resuming recording")
            startRecording()
        }
    }

    // MARK: - Flutter Method Channel

    func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        switch call.method {
        case "start":
            accumulatedText = ""
            wordScores.removeAll()
            tinyAsr.reset()
            startRecording()
            result(nil)

        case "stop":
            stopRecording()
            result(nil)

        case "setTargetWords":
            guard let args = call.arguments as? [String: Any],
                  let words = args["words"] as? [String] else {
                result(FlutterError(code: "INVALID_ARGS", message: "Words list is null", details: nil))
                return
            }
            let language = args["language"] as? String ?? "sanskrit"
            let mode = args["mode"] as? String ?? "word"
            setTargetWords(words: words, language: language, mode: mode)
            accumulatedText = ""
            wordScores.removeAll()
            tinyAsr.reset()
            currentWordIndex = 0
            result(nil)

        case "setCurrentWordIndex":
            guard let args = call.arguments as? [String: Any],
                  let index = args["index"] as? Int else {
                result(FlutterError(code: "INVALID_ARGS", message: "Index is null", details: nil))
                return
            }
            currentWordIndex = index
            print("ASR: 📍 Current word index updated to: \(index)")
            result(nil)

        case "clearBuffer":
            accumulatedText = ""
            wordScores.removeAll()
            tinyAsr.reset()
            print("ASR: 🧹 Buffer and scores cleared manually")
            result(nil)

        default:
            result(FlutterMethodNotImplemented)
        }
    }

    // MARK: - Flutter Stream Handler

    func onListen(withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink) -> FlutterError? {
        self.eventSink = events
        return nil
    }

    func onCancel(withArguments arguments: Any?) -> FlutterError? {
        self.eventSink = nil
        return nil
    }

    // MARK: - Initialization

    /// The files are in ios/Runner/models (not in git, see tools/build_ios.sh).
    private static func loadTinyAsr(_ tinyAsr: TinyAsr) -> Bool {
        func find(_ name: String, _ type: String) -> String? {
            Bundle.main.path(forResource: name, ofType: type) ?? Bundle.main.path(forResource: "models/\(name)", ofType: type)
        }
        guard let model = find("sanskrit", "tzf"), let vad = find("silero_vad", "onnx") else {
            print("ASR: ⚠️ sanskrit.tzf or silero_vad.onnx is not in the app, using the ONNX model")
            return false
        }
        do {
            try tinyAsr.load(modelPath: model, vadPath: vad)
            print("ASR: ✅ TinyASR ready")
            return true
        } catch {
            print("ASR: ❌ TinyASR init failed, using the ONNX model: \(error.localizedDescription)")
            return false
        }
    }

    private func initOnnx() {
        do {
            ortEnv = try ORTEnv(loggingLevel: ORTLoggingLevel.warning)

            // Cache model file (like Android)
            // Note: iOS bundles files at root level, not in models/ subfolder
            guard let modelPath = copyAssetToCache(name: "model_quantized", fileExtension: "onnx") else {
                print("ASR: ❌ Model file not found in bundle or cache")
                return
            }

            print("ASR: 📂 Loading model from: \(modelPath)")

            let options = try ORTSessionOptions()
            try options.setIntraOpNumThreads(1)
            try options.setGraphOptimizationLevel(ORTGraphOptimizationLevel.all)

            ortSession = try ORTSession(env: ortEnv!, modelPath: modelPath, sessionOptions: options)

            // Try both paths: root level (iOS sync group) and models/ subfolder
            var vocabPath = Bundle.main.path(forResource: "grapheme_vocab", ofType: "json")
            if vocabPath == nil {
                vocabPath = Bundle.main.path(forResource: "models/grapheme_vocab", ofType: "json")
            }

            if let path = vocabPath,
               let vocabJson = try? String(contentsOfFile: path, encoding: .utf8) {
                decoder = CTCGraphemeDecoder.fromJson(vocabJson)
                print("ASR: ✅ Vocab loaded from: \(path)")
            } else {
                print("ASR: ⚠️ Could not load grapheme_vocab.json")
            }

            print("ASR: ✅ ONNX initialized")
        } catch {
            print("ASR: ❌ ONNX init failed: \(error)")
        }
    }

    private func copyAssetToCache(name: String, fileExtension: String) -> String? {
        guard let cacheDir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else { return nil }
        let fileName = "\(name).\(fileExtension)"
        let destinationUrl = cacheDir.appendingPathComponent(fileName)
        let destinationPath = destinationUrl.path

        if FileManager.default.fileExists(atPath: destinationPath) {
            // Already cached
            print("ASR: 📦 Using cached \(fileName)")
            return destinationPath
        }

        // Not in cache, copy from Bundle
        // Try root level first (iOS sync group puts files at root), then models/ subfolder
        var bundlePath = Bundle.main.path(forResource: name, ofType: fileExtension)
        if bundlePath == nil {
            bundlePath = Bundle.main.path(forResource: "models/\(name)", ofType: fileExtension)
        }

        guard let sourcePath = bundlePath else {
            print("ASR: ❌ \(fileName) not found in bundle (tried root and models/)")
            return nil
        }

        print("ASR: 📂 Found \(fileName) at: \(sourcePath)")

        do {
            try FileManager.default.copyItem(atPath: sourcePath, toPath: destinationPath)
            print("ASR: 📦 Copied \(fileName) to cache")
            return destinationPath
        } catch {
            print("ASR: ❌ Failed to copy \(fileName) to cache: \(error)")
            // Fallback to bundle path if copy fails
            return sourcePath
        }
    }

    private func setTargetWords(words: [String], language: String, mode: String = "word") {
        targetWords = words
        currentLanguage = language
        currentMode = mode
        print("ASR: 🎯 Target words set: \(words.count) | Language: \(language) | Mode: \(mode)")
        if words.count > 0 {
            print("ASR: 🎯 First 3 words: \(words.prefix(3))")
        }

        // Log ONNX status
        print("ASR: 📊 ONNX Status - Session: \(ortSession != nil), Env: \(ortEnv != nil), Decoder: \(decoder != nil)")
    }

    // MARK: - Recording Control

    private func startRecording() {
        if isRecording {
            print("ASR: ⚠️ Already recording, ignoring start request")
            return
        }

        print("ASR: 🎬 Starting recording for language: \(currentLanguage)")

        let audioSession = AVAudioSession.sharedInstance()
        do {
            try audioSession.setCategory(.playAndRecord, mode: .measurement, options: [.defaultToSpeaker, .allowBluetooth, .mixWithOthers])
            try audioSession.setActive(true, options: .notifyOthersOnDeactivation)
            print("ASR: ✅ AudioSession configured successfully")
        } catch {
            print("ASR: ❌ AudioSession setup failed: \(error)")
        }

        if currentLanguage == "hindi" {
            startHindiRecognition()
        } else {
            startSanskritRecognition()
        }

        isRecording = true
        print("ASR: ✅ Recording started, isRecording = \(isRecording)")
    }

    private func stopRecording() {
        if !isRecording { return }

        if currentLanguage == "hindi" {
            stopHindiRecognition()
        } else {
            stopSanskritRecognition()
        }

        isRecording = false
    }

    // MARK: - Sanskrit Recognition (ONNX)

    private func startSanskritRecognition() {
        let inputNode = audioEngine.inputNode
        let inputFormat = inputNode.outputFormat(forBus: 0)

        // We want 16kHz Mono Float32
        let recordingFormat = AVAudioFormat(commonFormat: .pcmFormatFloat32, sampleRate: nativeSampleRate, channels: 1, interleaved: false)!

        // Install tap on inputNode
        // Note: Installing tap on inputNode at a specific format automatically handles conversion?
        // No, best practice is to tap at input format and convert.

        // However, we can use a converter.
        guard let converter = AVAudioConverter(from: inputFormat, to: recordingFormat) else {
            print("ASR: ❌ Could not create audio converter")
            return
        }

        inputNode.installTap(onBus: 0, bufferSize: 1024, format: inputFormat) { [weak self] (buffer, time) in
            guard let self = self else { return }

            // Convert buffer. Each one is handed over once: the converter asks until it is told there is no more
            var handedOver = false
            let inputCallback: AVAudioConverterInputBlock = { inNumPackets, outStatus in
                if handedOver {
                    outStatus.pointee = .noDataNow
                    return nil
                }
                handedOver = true
                outStatus.pointee = .haveData
                return buffer
            }

            guard let convertedBuffer = AVAudioPCMBuffer(pcmFormat: recordingFormat, frameCapacity: AVAudioFrameCount(Double(buffer.frameLength) * recordingFormat.sampleRate / inputFormat.sampleRate) + 64) else { return }

            var error: NSError?
            converter.convert(to: convertedBuffer, error: &error, withInputFrom: inputCallback)

            if let floatData = convertedBuffer.floatChannelData {
                let frameCount = Int(convertedBuffer.frameLength)
                if frameCount == 0 { return }
                let ptr = floatData[0] // Mono

                // Process audio chunk
                var chunk = [Float]()
                var sum: Float = 0

                for i in 0..<frameCount {
                    let sample = ptr[i]
                    chunk.append(sample)
                    sum += sample * sample
                }

                // RMS Calculation
                let rawRms = sqrt(sum / Float(frameCount))
                self.smoothedRMS = AudioUtils.smoothRms(rawRms, previous: self.smoothedRMS)
                let currentRms = self.smoothedRMS

                // Send RMS update throttled
                let now = Date().timeIntervalSince1970
                if now - self.lastUiUpdateTime >= self.UI_UPDATE_INTERVAL {
                    self.lastUiUpdateTime = now
                    DispatchQueue.main.async {
                        self.eventSink?([
                            "rms": currentRms,
                            "recognized": "",
                            "scores": []
                        ])
                    }
                }

                if self.tinyAsr.isReady {
                    self.tinyAsr.push(chunk, rms: currentRms)
                    return
                }

                // Accumulate buffer for inference (1 second chunks roughly)
                // Actually ONNX expects [1, N] tensor. We can feed chunks of 16000 samples.

                self.inferenceQueue.async {
                    self.buffer.append(contentsOf: chunk)

                    // Debug buffer growth (print every ~10 chunks i.e. ~1 sec)
                    // if self.buffer.count % 16000 < 1024 {
                    //    print("ASR: 🔋 Buffer size: \(self.buffer.count) / \(self.SPECIFIED_SAMPLE_RATE)")
                    // }

                    if self.buffer.count >= self.SPECIFIED_SAMPLE_RATE {
                        // Take 1 sec
                        let inferenceChunk = Array(self.buffer.prefix(self.SPECIFIED_SAMPLE_RATE))
                        self.buffer.removeFirst(self.SPECIFIED_SAMPLE_RATE)

                        self.runOnnx(audio: inferenceChunk, rms: currentRms)
                    }
                }
            }
        }

        do {
            audioEngine.prepare()
            try audioEngine.start()
            print("ASR: 🎙 Sanskrit recording started")
        } catch {
            print("ASR: ❌ Engine start failed: \(error)")
        }
    }

    private func stopSanskritRecognition() {
        audioEngine.inputNode.removeTap(onBus: 0)
        audioEngine.stop()
        buffer.removeAll()
        tinyAsr.finish()
    }

    private func runOnnx(audio: [Float], rms: Float) {
        guard let session = ortSession, let env = ortEnv, let decoder = decoder else {
            print("ASR: ❌ runOnnx skipped - Missing components: Session=\(ortSession != nil), Env=\(ortEnv != nil), Decoder=\(decoder != nil)")
            return
        }

        // Debug: Log inference start for high RMS (speech) to avoid flooding logs during silence
        if rms > SPEECH_THRESHOLD {
             // print("ASR: 🚀 Running inference on \(audio.count) samples (RMS: \(String(format: "%.4f", rms)))")
        }

        if rms < SPEECH_THRESHOLD {
            // Silence handling
             let now = Date().timeIntervalSince1970
             if !accumulatedText.isEmpty && (now - lastSpeechTime) > SILENCE_CLEAR_DELAY {
                 accumulatedText = ""
                 print("ASR: 🧹 Silence clear")
             }
            return
        }

        lastSpeechTime = Date().timeIntervalSince1970

        do {
            // Prepare input tensor
            // Shape [1, N]
            let shape: [NSNumber] = [1, NSNumber(value: audio.count)]
            let inputData = NSMutableData(bytes: audio, length: audio.count * MemoryLayout<Float>.size)
            let inputTensor = try ORTValue(
                tensorData: inputData,
                elementType: .float,
                shape: shape
            )

            // Run inference
            let inputName = try session.inputNames()[0]
            let outputs = try session.run(withInputs: [inputName: inputTensor], outputNames: Set(), runOptions: nil)

            guard let outputTensor = outputs.values.first,
                  let outputData = try? outputTensor.tensorData() as Data else {
                  print("ASR: ❌ Info: No output tensor or data")
                  return
            }

            // Output shape is [1, T, V] - usually [1, frames, vocab_size]
            // We need to decode logits.
            // Converting flat data to [frames][vocab]

            let tensorInfo = try outputTensor.tensorTypeAndShapeInfo()
            let outputShape = try tensorInfo.shape
            // e.g. [1, T, 72]
            let T = outputShape[1].intValue
            let V = outputShape[2].intValue

            let floatCount = outputData.count / MemoryLayout<Float>.size
            // print("ASR: 🧩 Output shape: \(outputShape) | Float count: \(floatCount)")

            var logits = [[Float]]()

            outputData.withUnsafeBytes { rawBuffer in
                 if let floatBuffer = rawBuffer.bindMemory(to: Float.self).baseAddress {
                     for t in 0..<T {
                         var frame = [Float]()
                         for v in 0..<V {
                             let index = t * V + v
                             frame.append(floatBuffer[index])
                         }
                         logits.append(frame)
                     }
                 }
            }

            let recognized = decoder.decode(logits: logits).trimmingCharacters(in: .whitespacesAndNewlines)

            // LOGGING: Raw model output (Matches Android Log.d("ASR_MODEL", ...))
            if !recognized.isEmpty {
                 print("ASR: 🤖 MODEL_OUTPUT: '\(recognized)' | RMS: \(String(format: "%.4f", rms))")
            }

            if !recognized.isEmpty {
                // Sandhi processing
                var processed = recognized
                if let sp = sandhiProcessor {
                    let sandhiProcessed = sp.processSandhi(recognized, targetWords: targetWords)
                    if sandhiProcessed != recognized {
                         print("ASR: 🔄 Sandhi: '\(recognized)' → '\(sandhiProcessed)'")
                    }
                    processed = sandhiProcessed
                }

                // Accumulate
                if !processed.isEmpty && processed != " " {
                    // Remove ALL spaces before adding to buffer
                    let cleaned = processed.replacingOccurrences(of: "\\s+", with: "", options: .regularExpression)
                    accumulatedText += cleaned

                    // Keep buffer manageable
                    if accumulatedText.count > 80 {
                        accumulatedText = String(accumulatedText.suffix(80))
                        print("ASR: 🔄 Buffer trimmed to 80 chars: '\(accumulatedText)'")
                    }
                }

                print("ASR: 🗣 Fragment: '\(processed)' || Recognized: '\(recognized)' | Acc: '\(accumulatedText)'")

                // Words are scored in Dart (lib/services/word_sound_scorer.dart), the same on every platform
                DispatchQueue.main.async {
                    self.eventSink?([
                        "rms": rms,
                        "recognized": self.accumulatedText
                    ])
                }
            } else {
                 // Silence/No recognition handling
                 // print("ASR: 🔇 Silence (RMS: \(String(format: "%.4f", rms)))")
            }
        } catch {
            print("ASR: ❌ Inference error: \(error)")
        }
    }

    // MARK: - Scoring Logic (Ported from Kotlin)

    private func calculateScores(accumulated: String) -> [Float] {
        if targetWords.isEmpty { return [] }

        var scores = [Float](repeating: 0.0, count: targetWords.count)
        let accNorm = AudioUtils.normalizeText(accumulated).lowercased()

        print("ASR: 🧮 Scoring - Normalized Accumulated: '\(accNorm)'")

        if accNorm.count < 2 || accNorm.count > 60 {
             // Return existing scores
             for i in 0..<targetWords.count {
                 scores[i] = wordScores[i] ?? 0.0
             }
             return scores
        }

        let accVariations = sandhiProcessor?.getSandhiVariations(accumulated).map { AudioUtils.normalizeText($0).lowercased() } ?? [accNorm]
        if accVariations.count > 1 {
            print("ASR: 🔀 Variations: \(accVariations)")
        }

        // Determine matching window based on mode
        let windowStart = currentWordIndex
        var lookahead = 3
        if currentMode == "fluent" {
            lookahead = 6
        } else if currentMode == "word" { // Actually varna mode is detected differently in Android but here let's stick to 3 for word unless single char
            lookahead = 3
        }

        let windowEnd = min(currentWordIndex + lookahead, targetWords.count)

        for i in windowStart..<windowEnd {
            let target = AudioUtils.normalizeText(targetWords[i]).lowercased()
            let existingScore = wordScores[i] ?? 0.0

            var newScore: Float = 0.0

            // Debug matching for current window
            // print("ASR: 🔍 Checking target matches for word['\(target)'] index: \(i)")

            // Min buffer length check
            let minBufferLength = target.count <= 1 ? 2 : 2
            if accNorm.count < minBufferLength {
                scores[i] = existingScore
                continue
            }

            for variation in accVariations {
                if variation.contains(target) {
                    let lengthRatio = Float(target.count) / Float(variation.count)

                    var minRatio: Float = 0.06
                    if target.count <= 1 { minRatio = 0.50 }
                    else if target.count <= 2 { minRatio = 0.04 }
                    else if target.count <= 4 { minRatio = 0.05 }
                    else if target.count <= 6 { minRatio = 0.05 }

                    if lengthRatio >= minRatio {
                        newScore = max(newScore, 1.0)
                        print("ASR: ✅ Match found for '\(target)' in '\(variation)' (Ratio: \(lengthRatio))")
                        break
                    } else {
                        // print("ASR: ⚠️ Match candidate ignored '\(target)' ratio \(lengthRatio) < \(minRatio)")
                    }
                }
            }

            // Fuzzy match if no exact match
            if newScore < 0.7 && target.count > 2 {
               // Simple fuzzy containment (simplified vs Kotlin's full phonetic edit distance for now)
               // You might want to implement the full phonetic logic in AudioUtils if needed
            }

            scores[i] = max(newScore, existingScore)
            if scores[i] > existingScore {
                wordScores[i] = scores[i]
                print("ASR: 📈 New high score for index \(i): \(scores[i])")
            }
        }

        // Fill back previous scores
        for i in 0..<targetWords.count {
            if scores[i] == 0.0 {
                scores[i] = wordScores[i] ?? 0.0
            }
        }

        return scores
    }

    // MARK: - Hindi Recognition (SFSpeechRecognizer)

    private func startHindiRecognition() {
        if recognitionTask != nil {
            recognitionTask?.cancel()
            recognitionTask = nil
        }

        // Use existing audio engine setup
        let inputNode = audioEngine.inputNode
        let recordingFormat = inputNode.outputFormat(forBus: 0)

        recognitionRequest = SFSpeechAudioBufferRecognitionRequest()
        guard let recognitionRequest = recognitionRequest else { return }

        recognitionRequest.shouldReportPartialResults = true
        if #available(iOS 13, *) {
            recognitionRequest.requiresOnDeviceRecognition = false // Use server for better Hindi (or check what's better)
        }

        recognitionTask = speechRecognizer?.recognitionTask(with: recognitionRequest) { [weak self] result, error in
            guard let self = self else { return }

            var isFinal = false

            if let result = result {
                let recognized = result.bestTranscription.formattedString
                // print("ASR: 🤖 Hindi: \(recognized)")
                self.processHindiRecognition(recognized)
                isFinal = result.isFinal
            }

            if error != nil || isFinal {
                self.stopRecording() // Or just restart? Kotlin restarts.
                // For simplicity, we restart if we are still "isRecording"
                if self.isRecording && error == nil {
                     // Restart for continuous listening?
                     // SFSpeechRecognizer has limits (1 min).
                     // Usually implement restart logic.
                }
            }
        }

        inputNode.installTap(onBus: 0, bufferSize: 1024, format: recordingFormat) { (buffer, time) in
             self.recognitionRequest?.append(buffer)
             // RMS update for UI (just fake it or calculate real RMS)
             // We can calculate RMS here too
             let channels = buffer.floatChannelData
             let ptr = channels![0]
             var sum: Float = 0
             let count = Int(buffer.frameLength)
             for i in 0..<count {
                 sum += ptr[i] * ptr[i]
             }
             let rms = sqrt(sum / Float(count))

            DispatchQueue.main.async {
                // Throttle?
                 self.eventSink?([
                     "rms": rms, // Send real RMS to animate UI
                     "recognized": "",
                     "scores": []
                 ])
            }
        }

        audioEngine.prepare()
        try? audioEngine.start()
    }

    private func stopHindiRecognition() {
        audioEngine.stop()
        audioEngine.inputNode.removeTap(onBus: 0)
        recognitionRequest?.endAudio()
        recognitionTask?.cancel()
        recognitionRequest = nil
        recognitionTask = nil
    }

    private func processHindiRecognition(_ text: String) {
        let clean = text.replacingOccurrences(of: "\\s+", with: "", options: .regularExpression)
        accumulatedText += clean
        if accumulatedText.count > 80 {
            accumulatedText = String(accumulatedText.suffix(80))
        }

        // Words are scored in Dart (lib/services/word_sound_scorer.dart), the same on every platform
        DispatchQueue.main.async {
            self.eventSink?([
                "rms": 0.1, // Dummy or handled in tap
                "recognized": self.accumulatedText
            ])
        }
    }
}
