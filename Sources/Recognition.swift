import Foundation

enum Language: String, CaseIterable, Identifiable {
    case automatic = "auto", english = "en", farsi = "fa"
    var id: String { rawValue }
    var label: String {
        switch self {
        case .automatic: return "Automatic"
        case .english: return "English"
        case .farsi: return "فارسی"
        }
    }
}

struct DictationError: LocalizedError {
    let message: String
    init(_ message: String) { self.message = message }
    var errorDescription: String? { message }
}

// All recognition calls and object lifetimes are confined to a single serial queue.
private final class SpeechPack {
    let handle: OpaquePointer
    init(at url: URL, vad: URL, code: String, threads: UInt32) throws {
        guard let model = loadRecognizer(url.path, vad.path, nil, 0) else {
            throw DictationError("Couldn’t load the speech models. Try reinstalling Porgu.")
        }
        let languages = (0..<recognizerLanguageCount(model)).compactMap { i in
            recognizerLanguage(model, i).map { String(cString: $0) }
        }
        guard languages.contains(code) else {
            freeRecognizer(model)
            throw DictationError("The model does not support \(code).")
        }
        setRecognizerThreads(model, threads)
        self.handle = model
    }
    deinit { freeRecognizer(handle) }
}

final class LocalModels {
    fileprivate let en: SpeechPack, fa: SpeechPack
    fileprivate let detector: OpaquePointer
    init(folder: URL) throws {
        let threads = UInt32(min(4, max(1, ProcessInfo.processInfo.activeProcessorCount / 2)))
        let vad = folder.appendingPathComponent(PORGU_ACTIVITY_FILE)
        en = try SpeechPack(at: folder.appendingPathComponent(PORGU_ENGLISH_FILE), vad: vad, code: "en", threads: threads)
        fa = try SpeechPack(at: folder.appendingPathComponent(PORGU_PERSIAN_FILE), vad: vad, code: "fa", threads: threads)
        guard let lidData = try? Data(contentsOf: folder.appendingPathComponent(PORGU_LANGUAGE_FILE)) else {
            throw DictationError("Couldn’t read the language detector. Try reinstalling Porgu.")
        }
        guard let vadData = try? Data(contentsOf: vad) else {
            throw DictationError("Couldn’t read the voice activity detector. Try reinstalling Porgu.")
        }
        guard let model = lidData.withUnsafeBytes({ raw in
            loadLanguageDetector(raw.bindMemory(to: UInt8.self).baseAddress, raw.count)
        }) else { throw DictationError("Cannot open the language detector.") }
        let result = vadData.withUnsafeBytes { raw in
            setVoiceActivityDetector(model, raw.bindMemory(to: UInt8.self).baseAddress, raw.count)
        }
        guard result == 0 else {
            freeLanguageDetector(model)
            throw DictationError("Cannot open the voice activity detector.")
        }
        setLanguageDetectorThreads(model, threads)
        detector = model
    }
    deinit { freeLanguageDetector(detector) }
}

struct Word: Decodable {
    let text: String
    let join: Bool?
}

private struct RecognitionEvent: Decodable {
    let type: String
    let words: [Word]?
}

struct Transcript {
    let text: String
    let language: Language

    // Respect the model's join flag, including punctuation and Persian half-spaces.
    static func render(_ words: [Word], language: Language, tidy: Bool) -> String {
        var text = ""
        for word in words where !word.text.isEmpty {
            if !text.isEmpty && word.join != true { text += " " }
            text += word.text
        }
        return clean(text, language: language, tidy: tidy)
    }

    static func clean(_ raw: String, language: Language, tidy: Bool) -> String {
        // Return cannot be injected by a transcription, even in verbatim mode.
        var value = raw.components(separatedBy: .newlines.union(.controlCharacters)
            .subtracting(CharacterSet(charactersIn: "\u{200C}\u{200D}"))).joined(separator: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard tidy, !value.isEmpty else { return value }
        func replace(_ pattern: String, with replacement: String) {
            value = value.replacingOccurrences(of: pattern, with: replacement, options: .regularExpression)
        }
        if language == .english {
            replace(#"(?i)(^|\s)(?:u+h+|u+m+|e+r+m+)[,]?(?=\s|$)"#, with: "$1")
        } else if language == .farsi {
            value = value.replacingOccurrences(of: "ي", with: "ی").replacingOccurrences(of: "ك", with: "ک")
            replace(#"(?<=[\p{Arabic}])\s*\?"#, with: "؟")
            replace(#"(?<=[\p{Arabic}])\s*,"#, with: "،")
        }
        replace(#"\s+"#, with: " ")
        replace(#"\s+([,.;:!?،؛؟])"#, with: "$1")
        value = value.trimmingCharacters(in: .whitespacesAndNewlines)
        if language == .english, let first = value.first, first.isLowercase,
           value.prefix(while: { $0.isLetter }).allSatisfy({ $0.isLowercase }) {
            value = String(first).uppercased() + String(value.dropFirst())
        }
        return value
    }
}

// Keep the opening audio during language detection, then replay it once
// before streaming the remaining samples to the recognizer.
final class Utterance {
    private let models: LocalModels
    private var language: Language
    private var session: OpaquePointer?
    private var prefix = [Float]()
    private var nextDetection = 3 * 16_000
    private var words = [Word]()
    private var finished = false
    private let decoder = JSONDecoder()

    init(models: LocalModels, language: Language) {
        self.models = models
        self.language = language
    }
    deinit { if let session { freeSpeechSession(session) } }

    func push(_ samples: [Float]) throws {
        guard !finished, !samples.isEmpty else { return }
        if language == .automatic {
            prefix.append(contentsOf: samples)
            if prefix.count >= nextDetection {
                try identify(final: false)
                nextDetection = prefix.count + 2 * 16_000
            }
        } else {
            try feed(samples)
        }
    }

    private func identify(final: Bool) throws {
        guard !prefix.isEmpty else { return }
        var code = [CChar](repeating: 0, count: 32)
        var probability: Float = 0
        let status = prefix.withUnsafeBufferPointer { buf in
            detectLanguage(models.detector, buf.baseAddress, buf.count, "fa,en", &code, 32, &probability)
        }
        guard status >= 0 else { throw DictationError("Language detection failed.") }
        // If there is only silence keep a little pre-roll, not minutes of audio.
        if status == 0 {
            if prefix.count > 8 * 16_000 { prefix = Array(prefix.suffix(16_000)) }
            return
        }
        guard final || probability >= 0.65 || prefix.count >= 8 * 16_000 else { return }
        guard let picked = Language(rawValue: String(cString: code)), picked != .automatic else {
            throw DictationError("Unexpected language result.")
        }
        language = picked
        try feed(prefix)
        prefix.removeAll()
    }

    private func feed(_ samples: [Float]) throws {
        if session == nil {
            let pack = language == .farsi ? models.fa : models.en
            session = newSpeechSession(pack.handle, language.rawValue, nil, 4, 1, nil, 0)
            guard session != nil else { throw DictationError("Couldn’t start speech recognition.") }
        }
        // Keep native work bounded when flushing a long detection prefix.
        try samples.withUnsafeBufferPointer { buffer in
            guard let base = buffer.baseAddress else { return }
            for i in stride(from: 0, to: buffer.count, by: 5120) {
                try consume(pushSpeechSamples(session, base.advanced(by: i), min(5120, buffer.count - i)))
            }
        }
    }

    private func consume(_ json: UnsafePointer<CChar>?) throws {
        guard let json else { throw DictationError("Recognition failed.") }
        let events = try decoder.decode([RecognitionEvent].self, from: Data(bytes: json, count: strlen(json)))
        for event in events {
            switch event.type {
            case "commit": words += event.words ?? []
            case "replace": words = event.words ?? []
            default: break // Never type partial hypotheses.
            }
        }
    }

    func finish(tidy: Bool) throws -> Transcript? {
        guard !finished else { return nil }
        finished = true
        if language == .automatic { try identify(final: true) }
        guard let session else { return nil }
        try consume(finishSpeechSession(session))
        let text = Transcript.render(words, language: language, tidy: tidy)
        guard !text.isEmpty else { return nil }
        return Transcript(text: text, language: language)
    }
}
