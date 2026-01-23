class WebASR {
    constructor() {
        this.session = null;
        this.isRecording = false;
        this.audioContext = null;
        this.processor = null;
        this.source = null;
        this.stream = null;
        this.audioBuffer = [];
        this.inputName = null;
        this.vocab = null;
        this.blankId = 0;
        this.idToToken = {};
        this.targetRate = 16000;
        this.onResult = null;
    }

    async init() {
        console.log("WebASR: Initializing...");

        if (typeof ort === 'undefined') {
            console.error("WebASR: ONNX Runtime not available");
            return false;
        }

        try {
            // Load Vocab
            const vocabResponse = await fetch('models/grapheme_vocab.json');
            const vocabJson = await vocabResponse.json();
            this.initDecoder(vocabJson);

            // Load Model
            // Use wasm execution provider
            const sessionOptions = {
                executionProviders: ['wasm'],
                graphOptimizationLevel: 'all'
            };

            this.session = await ort.InferenceSession.create('models/model_quantized.onnx', sessionOptions);
            this.inputName = this.session.inputNames[0];

            console.log("WebASR: Model loaded successfully");
            return true;
        } catch (e) {
            console.error("WebASR: Init failed", e);
            return false;
        }
    }

    initDecoder(vocabMap) {
        this.idToToken = {};
        this.blankId = 0;

        for (const [char, id] of Object.entries(vocabMap)) {
            this.idToToken[id] = char;
            if (char === "" || char === "<pad>" || char === "<blank>") {
                this.blankId = id;
            }
        }
    }

    decode(logits) {
        if (!logits || !logits.data) return "";

        const dims = logits.dims;
        const timeSteps = dims[1];
        const vocabSize = dims[2];
        const data = logits.data; // Float32Array

        let out = "";
        let prev = -1;

        for (let t = 0; t < timeSteps; t++) {
            let maxIdx = 0;
            let maxVal = data[t * vocabSize + 0];

            for (let v = 1; v < vocabSize; v++) {
                const val = data[t * vocabSize + v];
                if (val > maxVal) {
                    maxVal = val;
                    maxIdx = v;
                }
            }

            if (maxIdx !== prev && maxIdx !== this.blankId) {
                out += (this.idToToken[maxIdx] || "");
            }
            prev = maxIdx;
        }
        return out;
    }

    // Initialize AudioContext lazily but persisted
    getAudioContext() {
        if (!this.audioContext) {
            const AudioContext = window.AudioContext || window.webkitAudioContext;
            this.audioContext = new AudioContext();
        }
        return this.audioContext;
    }

    async start(onResultCallback) {
        if (this.isRecording) {
            console.warn("WebASR: Already recording");
            return;
        }

        try {
            this.onResult = onResultCallback;

            // Request microphone access
            this.stream = await navigator.mediaDevices.getUserMedia({
                audio: {
                    echoCancellation: true,
                    noiseSuppression: true,
                    autoGainControl: true
                }
            });

            this.audioContext = this.getAudioContext();

            // Always try to resume context (required if previous state was suspended)
            if (this.audioContext.state === 'suspended') {
                 try {
                    await this.audioContext.resume();
                 } catch (e) {
                     console.warn("WebASR: Could not resume AudioContext (user gesture needed?)", e);
                 }
            }

            console.log(`WebASR: AudioContext active at ${this.audioContext.sampleRate}Hz`);

            this.source = this.audioContext.createMediaStreamSource(this.stream);

            // Use ScriptProcessor
            this.processor = this.audioContext.createScriptProcessor(4096, 1, 1);

            this.source.connect(this.processor);
            this.processor.connect(this.audioContext.destination);

            this.processor.onaudioprocess = (e) => this.processAudio(e);

            this.isRecording = true;
            this.audioBuffer = [];
            console.log("WebASR: Recording started");

        } catch (e) {
            console.error("WebASR: Start failed", e);
            if (this.onResult) this.onResult(0.0, "ERROR: " + e.message);
            this.stop();
        }
    }

    stop() {
        console.log("WebASR: Stopping...");

        if (this.processor) {
            this.processor.disconnect();
            this.processor.onaudioprocess = null;
        }

        if (this.source) {
            this.source.disconnect();
        }

        if (this.stream) {
            this.stream.getTracks().forEach(track => track.stop());
        }

        // DO NOT CLOSE AudioContext. Just suspend it to save battery?
        // Actually, just disconnecting nodes is enough.
        // Suspending helps indicate "inactive" state.
        if (this.audioContext && this.audioContext.state === 'running') {
            this.audioContext.suspend().catch(e => console.warn("Error suspending context", e));
        }

        this.isRecording = false;
        this.processor = null;
        this.source = null;
        this.stream = null;
        // Keep this.audioContext alive

        console.log("WebASR: Stopped (context maintained)");
    }

    async processAudio(e) {
        if (!this.isRecording) return;

        try {
            const inputData = e.inputBuffer.getChannelData(0); // Float32Array
            const contextRate = this.audioContext.sampleRate;

            let pcmData = inputData;
            if (contextRate !== this.targetRate) {
                pcmData = this.resample(inputData, contextRate, this.targetRate);
            }

            // Calculate RMS
            let sum = 0;
            for (let i = 0; i < pcmData.length; i++) {
                sum += pcmData[i] * pcmData[i];
            }
            const rms = Math.sqrt(sum / pcmData.length);

            // Accumulate audio
            for (let i = 0; i < pcmData.length; i++) {
                this.audioBuffer.push(pcmData[i]);
            }

            // Process chunks
            if (this.audioBuffer.length >= 16000) {
                const chunk = new Float32Array(this.audioBuffer.slice(0, 16000));
                this.audioBuffer = []; // Clear buffer

                // Run Inference
                await this.runInference(chunk, rms);
            } else {
                 if (this.onResult && rms > 0.001) {
                     this.onResult(rms, "");
                 }
            }
        } catch (e) {
            console.error("WebASR: Process audio error", e);
        }
    }

    async runInference(audioData, rms) {
        if (!this.session) return;

        try {
            const tensor = new ort.Tensor('float32', audioData, [1, audioData.length]);

            const feeds = {};
            feeds[this.inputName] = tensor;

            const results = await this.session.run(feeds);
            const logits = results[Object.keys(results)[0]];

            const text = this.decode(logits);

            // Only log if something detailed found to reduce console spam (DebugService issue?)
            if (text && text.trim().length > 0) {
                 // console.log(`WebASR: Found: "${text}"`); // Reduced log
                 if (this.onResult) this.onResult(rms, text);
            } else if (this.onResult) {
                 this.onResult(rms, ""); // Pulse
            }

        } catch (e) {
            // console.error("WebASR: Inference error", e);
            // Suppress repeating errors
        }
    }

    resample(data, fromRate, toRate) {
        if (fromRate === toRate) return data;
        const ratio = fromRate / toRate;
        const newLength = Math.round(data.length / ratio);
        const result = new Float32Array(newLength);

        for (let i = 0; i < newLength; i++) {
            const idx = i * ratio;
            const idxInt = Math.floor(idx);

            if (idxInt < data.length) {
                const frac = idx - idxInt;
                if (idxInt + 1 < data.length) {
                    result[i] = data[idxInt] * (1 - frac) + data[idxInt + 1] * frac;
                } else {
                    result[i] = data[idxInt];
                }
            } else {
                result[i] = 0;
            }
        }
        return result;
    }
}

// Clean up old instance correctly
if (window.webASR && window.webASR.stop) {
    window.webASR.stop();
}

window.webASR = new WebASR();
console.log("WebASR loaded (v3)");
