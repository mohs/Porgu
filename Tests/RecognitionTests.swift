import Foundation

@main
struct RecognitionTests {
    static func main() throws {
        testLogic()
        let args = CommandLine.arguments
        let folder = URL(fileURLWithPath: args[1])
        try checkLoadFailures(folder: folder)
        let models = try LocalModels(folder: folder)
        for language in Language.allCases {
            let utterance = Utterance(models: models, language: language)
            for _ in 0..<10 { try utterance.push(Array(repeating: 0, count: 16_000)) }
            let silent = try utterance.finish(tidy: false)
            precondition(silent == nil, "False positive on silence")
            print("Silence passed (\(language.rawValue))")
        }
        for path in args.dropFirst(2) {
            let url = URL(fileURLWithPath: path)
            let expected = Language(rawValue: url.deletingPathExtension().lastPathComponent)!
            let samples = try Data(contentsOf: url).withUnsafeBytes { Array($0.bindMemory(to: Float.self)) }
            for selection in [expected, .automatic] {
                let utterance = Utterance(models: models, language: selection)
                for i in stride(from: 0, to: samples.count, by: 511) {
                    try utterance.push(Array(samples[i..<min(samples.count, i + 511)]))
                }
                let result = try utterance.finish(tidy: true)
                print("\(selection.rawValue) → \(result?.language.rawValue ?? "-") \(result?.text ?? "[empty]")")
                guard let result, result.language == expected, result.text.count > 4,
                      result.text.range(of: expected == .english ? "[a-zA-Z0-9]" : "[ء-ی]", options: .regularExpression) != nil
                else { throw DictationError("Incorrect or empty output for \(path)") }
                let reference = url.deletingPathExtension().appendingPathExtension("txt")
                if FileManager.default.fileExists(atPath: reference.path) {
                    let truth = try String(contentsOf: reference, encoding: .utf8)
                    let expectedWords = Set(truth.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }))
                    let actualWords = Set(result.text.lowercased().split(whereSeparator: { !$0.isLetter && !$0.isNumber }))
                    let common = expectedWords.intersection(actualWords)
                    guard common.count * 4 >= expectedWords.count * 3 else {
                        throw DictationError("Too few matching words for \(path)")
                    }
                }
                let duplicate = try utterance.finish(tidy: true)
                precondition(duplicate == nil)
            }
        }
    }

    // Exercise both the native loader and a failed file read without changing
    // the installed models. Settings should only receive an actionable message.
    static func checkLoadFailures(folder: URL) throws {
        let files = FileManager.default
        let temporary = files.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try files.createDirectory(at: temporary, withIntermediateDirectories: true)
        defer { try? files.removeItem(at: temporary) }

        func expect(_ message: String) throws {
            do {
                _ = try LocalModels(folder: temporary)
                preconditionFailure("Incomplete model folder loaded")
            } catch let error as DictationError {
                precondition(error.localizedDescription == message)
            }
        }

        try expect("Couldn’t load the speech models. Try reinstalling Porgu.")
        for name in [PORGU_ENGLISH_FILE, PORGU_PERSIAN_FILE, PORGU_ACTIVITY_FILE] {
            try files.createSymbolicLink(at: temporary.appendingPathComponent(name),
                                         withDestinationURL: folder.appendingPathComponent(name))
        }
        try expect("Couldn’t read the language detector. Try reinstalling Porgu.")
        print("User-facing model load errors passed.")
    }
}
