import Foundation

func testLogic() {
    testInsertion()
    testShortcuts()
    let words = [Word(text: "hello", join: false), Word(text: ",", join: true),
                 Word(text: "um", join: false), Word(text: "world", join: nil), Word(text: "!", join: true)]
    precondition(Transcript.render(words, language: .english, tidy: true) == "Hello, world!")
    precondition(Transcript.render(words, language: .english, tidy: false) == "hello, um world!")
    precondition(Transcript.clean("iPhone", language: .english, tidy: true) == "iPhone")
    precondition(Transcript.clean("سلام , شما كجا هستيد ?", language: .farsi, tidy: true) == "سلام، شما کجا هستید؟")
    precondition(Transcript.clean("می‌روم", language: .farsi, tidy: true) == "می‌روم")
    for tidy in [true, false] {
        let value = Transcript.clean("a\r\nb\u{2028}c\u{0000}d\u{000B}", language: .english, tidy: tidy)
        precondition(value.rangeOfCharacter(from: .newlines.union(.controlCharacters)) == nil)
    }
    print("Shortcut and formatting checks passed.")
}
