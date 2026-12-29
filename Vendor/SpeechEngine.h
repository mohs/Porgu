#pragma once
#include "tinyasr/include/tinyasr.h"
#include "tinyasr/include/tinylid.h"

// Use the original C declarations and link names, with descriptive Swift imports.
#define PORGU_IMPORT(fn, name) extern __typeof__(fn) fn __attribute__((swift_name(name)))
PORGU_IMPORT(tinyasr_load_file,      "loadRecognizer(_:_:_:_:)");
PORGU_IMPORT(tinyasr_free,           "freeRecognizer(_:)");
PORGU_IMPORT(tinyasr_lang_count,     "recognizerLanguageCount(_:)");
PORGU_IMPORT(tinyasr_lang,           "recognizerLanguage(_:_:)");
PORGU_IMPORT(tinyasr_set_threads,    "setRecognizerThreads(_:_:)");
PORGU_IMPORT(tinyasr_session_new,    "newSpeechSession(_:_:_:_:_:_:_:)");
PORGU_IMPORT(tinyasr_session_push,   "pushSpeechSamples(_:_:_:)");
PORGU_IMPORT(tinyasr_session_finish, "finishSpeechSession(_:)");
PORGU_IMPORT(tinyasr_session_free,   "freeSpeechSession(_:)");
PORGU_IMPORT(tinylid_load,           "loadLanguageDetector(_:_:)");
PORGU_IMPORT(tinylid_free,           "freeLanguageDetector(_:)");
PORGU_IMPORT(tinylid_set_vad,        "setVoiceActivityDetector(_:_:_:)");
PORGU_IMPORT(tinylid_set_threads,    "setLanguageDetectorThreads(_:_:)");
PORGU_IMPORT(tinylid_detect,         "detectLanguage(_:_:_:_:_:_:_:)");
#undef PORGU_IMPORT

#define PORGU_ENGLISH_FILE "en-ru-uk.tzf"
#define PORGU_PERSIAN_FILE "fa.tzf"
#define PORGU_ACTIVITY_FILE "silero_vad.onnx"
#define PORGU_LANGUAGE_FILE "tinylid.bin"
