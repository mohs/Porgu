# Developing Porgu

[Installation and everyday use](../README.md) · [راهنمای فارسی](FA.md)

## How dictation works

1. [Hotkey.swift](../Sources/Hotkey.swift) listens for the configured key and delegates press, release and cancellation to [Shortcut.swift](../Sources/Shortcut.swift). [App.swift](../Sources/App.swift) coordinates recording, finalization and text recovery. A session ID prevents late callbacks from typing after cancellation.
2. [Capture.swift](../Sources/Capture.swift) copies microphone buffers into a serial queue. AVAudioConverter produces mono Float32 samples at 16 kHz. The same queue processes speech and flushes the last samples on release.
3. [Recognition.swift](../Sources/Recognition.swift) selects a language, streams samples to the recognizer and consumes committed words. In Automatic mode, the language detector uses speech from the first few seconds of audio. Porgu replays the prefix into the selected recognizer so the opening words are retained.
4. [TextInsertion.swift](../Sources/TextInsertion.swift) checks the original app, window, focused element, editable ancestor and available selection. [InsertionPolicy.swift](../Sources/InsertionPolicy.swift) uses the control role, writability, selection range and accessibility ancestors. It prefers direct replacement when the field supports it. A web ancestor or missing range calls for a single targeted ⌘V because an acknowledged write can miss the editor’s input handlers. Porgu never retries an ambiguous write. The paste bridge snapshots the clipboard before sending ⌘V. It skips concealed, transient or unreadable data and snapshots larger than 16 MiB.
5. [Views.swift](../Sources/Views.swift) and [Overlay.swift](../Sources/Overlay.swift) provide the menu bar controls, setup and a nonactivating floating panel.

## Build inputs

The app links a prebuilt Rust static library through a [C header](../Vendor/SpeechEngine.h) that maps the native functions to Swift names. The [build script](../Build%20Porgu.command) verifies [checksums](../Checksums.txt) and expands the model files into the app bundle.

| File | Purpose |
| --- | --- |
| `Models/en-ru-uk.tzf.gz` | English recognition with language code `en` |
| `Models/fa.tzf.gz` | Persian recognition with language code `fa` |
| `Models/silero_vad.onnx.gz` | Voice activity detection for recognition and language selection |
| `Models/tinylid.bin.gz` | Spoken language identification restricted to English and Farsi |
| `Vendor/arm64/libtinyasr.a` | Apple Silicon library built from the [vendored sources](../Vendor/tinyasr) with Rust 1.94.0 |

See [ThirdParty.txt](../Resources/ThirdParty.txt) for pinned upstream revisions. When changing a model, verify its digest against the upstream release before updating the checksum file.

## Running the checks

From the repository root, run the following commands on an Apple Silicon Mac with current Command Line Tools.

```bash
./Scripts/test.sh
PORGU_REVEAL=0 /bin/bash "Build Porgu.command"
codesign --verify --strict --verbose=2 dist/Porgu.app
```

The test script type-checks the complete app on macOS. On Linux it parses the Swift files and builds the speech engine with an installed Rust compiler and Cargo. Both paths compile the portable Swift tests, verify model digests, exercise key state and formatting, and run silence and [spoken fixtures](../Tests/Fixtures/README.md) through the engine without requesting microphone access.

Each language is tested in fixed and automatic mode. The checks require the correct language, at least 75% overlap with the distinct reference words, and no duplicate result on a second finish. Two clips establish that the integration works. They are too small a sample to measure general recognition accuracy.

On GitHub-hosted Macs, [ShortcutInputTests.swift](../Tests/macOS/ShortcutInputTests.swift) passes synthetic keyboard events through the local AppKit recorder and the global shortcut handler. It checks that ordinary Shift typing passes through, a held Shift starts dictation once, and recording a new combination temporarily disables the old shortcut. Only the selected physical key code and side-specific modifiers are stored for custom shortcuts.

On GitHub-hosted macOS runners, [WebPasteTests.swift](../Tests/macOS/WebPasteTests.swift) opens an offline WebKit page. It checks English and Persian selection replacement, input event counts, undo, focus cancellation and clipboard restoration. If the runner lacks permission to post keyboard events, the test uses the app’s own Paste action. Personal Macs skip this test to avoid touching the clipboard.

Run [Check browser and native text insertion](../.github/workflows/web-editors.yml) from Actions to test the full Accessibility and paste paths in separate processes. This optional CI job downloads a pinned Electron build, verifies its SHA-256 and opens [the local fixture](../Tests/macOS/Editor.html) in fresh Chrome and Electron profiles. It checks replacement in English and Persian, rejects a stale focus target and checks password detection. It also checks direct insertion into TextEdit and dictation into a Terminal prompt without sending Return. Neither browser is needed to build or run Porgu.

[Check Zed text insertion](../.github/workflows/zed.yml) launches a pinned Zed build on a disposable Mac with a fresh profile. It creates a new buffer, reads the inserted text back with Select All and Copy, and checks selection replacement and cursor movement. Custom editors can expose the focused element as the window itself. Porgu checks for a focused, nonmodal standard window without an attached sheet, an enabled unmodified Command-V menu item and no exposed controls besides window buttons. This behavior is independent of the app’s bundle ID. Porgu compares the window identity and title plus aggregate key-down and mouse-down counts before pasting. No keystrokes or click positions are stored.

### Manual checks on macOS

- Build and open the app offline. Grant microphone and Accessibility access and confirm the menu shows **Ready**.
- Test both languages in the setup field and in Notes. Select a phrase and replace it once. Silence and Esc should insert nothing.
- Try a browser field, chat composer, Electron editor and Terminal. Confirm that no message or command is submitted. Replace selected text and undo once. In a chat composer, check that the send button becomes enabled. Confirm that **Copy last dictation** expires after one minute or when a new recording starts. Check a password field using dummy text.
- Switch fields before release. The new target should stay untouched and a Copy panel should appear. Dismiss it or let it expire.
- In an editor that needs paste fallback, verify clipboard restoration. Make another copy during the restoration interval and confirm Porgu preserves it.
- Try each side of Shift, Control, Option and Command. Check ordinary typing and Escape. Record a function key, then a combination with Space and two modifiers. Release in different orders and verify that Space does not reach the text field. Cancel a change by switching apps and check the saved choice after restarting.
- Switch microphones and shortcuts. Test sleep during capture and check that the microphone stops. Verify open at login in System Settings.

## Rebuilding the engine

This step is optional. Install Rust with the `aarch64-apple-darwin` target first. The script uses Cargo offline and refreshes only the library checksum.

```bash
./Scripts/rebuild-engine.sh
git diff -- Checksums.txt
./Scripts/test.sh
```

## Packaging

Run `./Scripts/dmg.sh` on macOS to create `dist/Porgu.dmg`. The disk image includes the app, corresponding source, model files and notices. The default signature is local.

For a Developer ID release, set `PORGU_SIGN_IDENTITY` to a signing identity in your Keychain. Setting `PORGU_NOTARY_PROFILE` to an existing notarytool Keychain profile also submits the disk image to Apple and staples the result. This optional release step uses the network. Keep credentials out of the repository.

Before distributing the app, review the [GPL](../Vendor/tinyasr/LICENSE), [upstream additional permission](../Vendor/tinyasr/LICENSE-EXCEPTION.md) and [dependency notices](../Resources/ThirdParty.txt). Provide recipients with the corresponding source and applicable license text.

## Publishing a GitHub release

The [macOS workflow](../.github/workflows/macos.yml) runs on Apple Silicon. It calls [package-release.sh](../Scripts/package-release.sh) to run the tests and create a ZIP with a locally signed app. It extracts the ZIP, verifies the executable architecture and signature, compares the models with their originals and writes a SHA-256 checksum. It uses no Apple signing credentials.

1. Update the version and build number in `Resources/Info.plist`. Run **Build Porgu for macOS** on `main` and wait for a successful run. If a change does not trigger the workflow, select **Run workflow**. Record the run ID and its full commit SHA.
2. Create a draft release with tag `vX.Y.Z` matching the app version. Use the exact build commit SHA for the target. Keep the draft empty of assets.
3. Run [Attach a tested app to a draft release](../.github/workflows/attach-release.yml) from `main` with the numeric run and release IDs. It checks the draft target, version and hashes before attaching the ZIP and checksum. It leaves publication to the maintainer.
4. Verify the download, check the app on a Mac, and publish the draft. Keep the source archive and notices accessible alongside the binary.

A GitHub CLI example follows. Replace the first three values with your own run ID, version and release notes path.

```bash
run_id=123456789
tag=vX.Y.Z
notes=/path/to/notes.md
sha=$(gh run view "$run_id" --json headSha --jq .headSha)
gh release create "$tag" --draft --target "$sha" --title "Porgu ${tag#v}" --notes-file "$notes"
draft_id=$(gh api repos/mohs/Porgu/releases --jq ".[] | select(.draft and .tag_name == \"$tag\") | .id")
gh workflow run attach-release.yml --ref main -f run_id="$run_id" -f release_id="$draft_id"
```

### Developer ID and notarization

For smoother installation outside the Mac App Store, the Account Holder can [enroll in the Apple Developer Program](https://developer.apple.com/programs/enroll/) and create a [Developer ID Application certificate](https://developer.apple.com/help/account/certificates/create-developer-id-certificates/) in Xcode. Protect the associated private key in Keychain. Apple has [separate notarization instructions](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution).

Use the signed disk image procedure above on your release Mac for this path. The hosted ZIP workflow uses ad-hoc signing. Never commit signing keys, certificate exports or app-specific passwords.
