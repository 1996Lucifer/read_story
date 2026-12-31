import Foundation

/// On-device recogniser for Sanskrit (TinyASR, 16 kHz mono). The iPhone twin of TinyAsr.kt.
///
/// Every method may be called from any thread; the work is done on one background queue. `onText` is called on the
/// main thread with everything heard since the last `reset`.
final class TinyAsr {
    private let queue = DispatchQueue(label: "com.readstory.tinyasr", qos: .userInitiated)
    private let language: String
    private let onText: (_ text: String, _ rms: Float) -> Void

    // Used on `queue` only
    private var models: OpaquePointer?
    private var session: OpaquePointer?
    private var transcript = Transcript()

    // Guarded by `lock`. The count is raised by every reset, so that sound recorded before it is not worked through
    // and text heard before it is not shown after it.
    private let lock = NSLock()
    private var resetCount = 0
    private var ready = false

    init(language: String, onText: @escaping (_ text: String, _ rms: Float) -> Void) {
        self.language = language
        self.onText = onText
    }

    deinit {
        tinyasr_session_free(session)
        tinyasr_free(models)
    }

    var isReady: Bool { lock.withLock { ready } }

    /// Waits until the model is loaded (under a second or so): do not call it on the main thread.
    func load(modelPath: String, vadPath: String) throws {
        try queue.sync {
            var err = [CChar](repeating: 0, count: 512)
            guard let loaded = tinyasr_load_file(modelPath, vadPath, &err, err.count) else { throw Self.error(err) }
            tinyasr_set_threads(loaded, Self.fastCores)
            models = loaded
            lock.withLock { ready = true }
        }
    }

    /// Feeds audio in [-1, 1], as recorded (no gain).
    func push(_ pcm: [Float], rms: Float) {
        let count = lock.withLock { resetCount }
        queue.async { [weak self] in
            guard let self, self.isCurrent(count), let models = self.models else { return }
            if self.session == nil {
                var err = [CChar](repeating: 0, count: 512)
                self.session = tinyasr_session_new(models, self.language, { ProcessInfo.processInfo.systemUptime }, 0, 1, &err, err.count)
                if self.session == nil { print("ASR: ❌ TinyASR: \(Self.error(err).localizedDescription)") }
            }
            if self.transcript.apply(tinyasr_session_push(self.session, pcm, pcm.count)) { self.send(rms, count) }
        }
    }

    /// The reader stopped: settles the last words. The next `push` starts a new recording, the text stays.
    func finish() {
        let count = lock.withLock { resetCount }
        queue.async { [weak self] in
            guard let self, self.isCurrent(count), self.session != nil else { return }
            let changed = self.transcript.apply(tinyasr_session_finish(self.session))
            tinyasr_session_free(self.session)
            self.session = nil
            if changed { self.send(0, count) }
        }
    }

    /// Forgets what was heard (retry, new sentence).
    func reset() {
        lock.withLock { resetCount += 1 }
        queue.async { [weak self] in
            guard let self else { return }
            tinyasr_session_free(self.session)
            self.session = nil
            self.transcript = Transcript()
        }
    }

    private func isCurrent(_ count: Int) -> Bool { lock.withLock { count == resetCount } }

    private func send(_ rms: Float, _ count: Int) {
        let text = transcript.text
        DispatchQueue.main.async { [weak self] in
            guard let self, self.isCurrent(count) else { return }
            self.onText(text, rms)
        }
    }

    private static func error(_ message: [CChar]) -> NSError {
        NSError(domain: "TinyASR", code: 1, userInfo: [NSLocalizedDescriptionKey: String(cString: message)])
    }

    /// Number of performance cores: slower ones would hold them up.
    private static var fastCores: UInt32 {
        #if canImport(Darwin)
        var cores: Int32 = 0
        var size = MemoryLayout<Int32>.size
        if sysctlbyname("hw.perflevel0.physicalcpu", &cores, &size, nil, 0) == 0, cores > 0 { return UInt32(min(cores, 4)) }
        #endif
        return 1
    }

    /// Final words plus the not yet final ones, built from the library's JSON events.
    struct Transcript {
        private var done = ""
        private var open = ""
        private static let keep = 400

        var text: String { (done + open).trimmingCharacters(in: .whitespaces) }

        /// Returns true if `text` may have changed.
        mutating func apply(_ json: UnsafePointer<CChar>?) -> Bool {
            guard let json,
                  let events = try? JSONSerialization.jsonObject(with: Data(String(cString: json).utf8)) as? [[String: Any]]
            else { return false }
            var changed = false
            for event in events {
                switch event["type"] as? String {
                case "commit":
                    done += Self.join(event["words"])
                    open = ""
                    // Scoring looks at the newest words only; long sessions must not grow without end.
                    if done.count > 2 * Self.keep { done = String(done.suffix(Self.keep)) }
                    changed = true
                case "partial":
                    open = Self.join(event["open"]) + Self.join(event["tail"])
                    changed = true
                default:
                    break
                }
            }
            return changed
        }

        private static func join(_ words: Any?) -> String {
            (words as? [[String: Any]] ?? []).map { word in
                (word["join"] as? Bool == true ? "" : " ") + (word["text"] as? String ?? "")
            }.joined()
        }
    }
}
