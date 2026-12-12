# Dictation Notes

A focused Flutter app for capturing classroom dictation as notes. Speak
naturally, say punctuation out loud, flag lines to revisit, and export the
result as text or PDF. Notes are stored locally in SQLite.

## Features

- Continuous speech-to-text dictation with automatic restart and retry.
- Spoken punctuation: `full stop`, `comma`, `question mark`, `exclamation
  mark`, `colon`, `semicolon`, `new line`, `new paragraph`, `open/close
  bracket`, `open/close quote`, `dash`, and `slash`.
- Classroom mode presets (Standard desk, Far / lecture hall, Quiet / soft voice)
  that tune pause and listening windows for distant or soft speakers.
- Live partial transcript, sound-level meter, session timer, and pause/resume.
- Tap any line to flag it for review; review flags survive edits and exports.
- Sessions grouped by subject, searchable, and editable after recording.
- TXT sharing, clipboard copy, and formatted PDF export.
- Optional AI cleanup using any OpenAI-compatible chat completions endpoint.
  The API key is stored with `flutter_secure_storage`.
- Light, dark, and system themes plus a 14–30 pt transcript text size.
- Speech language picker backed by the device's installed recognizers.

## Requirements

- Flutter 3.50+ (this project was created with Flutter 3.50.2 / Dart 3.14.2).
- Android SDK with platform 37 and build tools (required by
  `permission_handler_android`); NDK 28.2 is installed by Gradle if needed.
- For iOS: macOS, Xcode, and a signing identity. iOS deployment target is 15.0.
- A physical device is strongly recommended for speech recognition. Emulators
  may not provide a usable speech service or microphone.

## Run

From the project directory:

```powershell
$env:JAVA_HOME = "C:\Program Files\Android\Android Studio\jbr"
$env:Path = "C:\src\flutter\bin;$env:Path"

flutter pub get
flutter doctor
flutter run
```

Use `flutter devices` to list targets and `flutter run -d <id>` to choose one.
On first launch, allow microphone access. If speech recognition is unavailable,
install an offline speech pack for the selected language in the device's speech
settings.

## Verify

```powershell
flutter analyze
dart test test/classroom_profile_test.dart test/spoken_punctuation_parser_test.dart test/notes_repository_test.dart
flutter test
flutter build apk --debug
```

`flutter analyze` is expected to report no issues. The classroom profile,
parser, and SQLite repository tests are pure Dart and also run with `dart test`.
`flutter test` additionally runs the settings persistence and widget smoke
tests. Tests cover classroom presets and persistence, spoken punctuation,
session summaries and counts, line ordering, review flags, replacement, and
cascade deletion.

## AI cleanup setup

Open **Settings → AI cleanup (optional)** and enter:

- Chat completions URL, for example
  `https://api.openai.com/v1/chat/completions`.
- Model name, for example `gpt-4o-mini`.
- An API key for that endpoint.

Cleanup is only sent when you choose **Clean up with AI** from a transcript
menu. The prompt instructs the model to fix punctuation, capitalization, and
paragraph boundaries without adding or removing content.

## Distant classroom audio

`pubspec.yaml` overrides `speech_to_text` with the vendored copy in
`third_party/speech_to_text`. That copy patches the Android plugin to:

- send `RecognizerIntent.EXTRA_AUDIO_SOURCE` as
  `MediaRecorder.AudioSource.VOICE_RECOGNITION` instead of the default
  near-field source, and
- forward the selected classroom preset's `pauseFor` to the recognizer's
  complete/possibly-complete silence timers.

The in-app **Classroom mode** chips switch between the presets at any time,
even mid-session, and the choice is saved with the other settings.

## Data and privacy

- Sessions and lines are stored in `dictation_notes.db` on the device.
- Speech audio is handled by the platform speech service; the app stores only
  recognized text.
- The AI key is kept in platform secure storage. Transcript text leaves the
  device only when you explicitly run AI cleanup or share an export.
- Deleting a session deletes its lines through a SQLite cascade.

## Project layout

```
lib/
  app.dart                 MaterialApp and theme wiring
  main.dart                dependency setup
  controllers/             settings, sessions, dictation state
  core/                    constants, date formats, themes
  models/                  sessions, lines, settings, speech status
  screens/                 home, dictation, session detail, settings
  services/                SQLite, speech plugin, export, LLM, permissions
  utils/                   spoken punctuation parser
  widgets/                 transcript feed, cards, indicators, empty states
test/                      classroom profile, parser, repository, settings, widget tests
third_party/speech_to_text/ vendored speech_to_text with the Android audio patch
```

## Troubleshooting

### `impellerc.exe` or `flutter_tester.exe` blocked by Windows

On a machine with **Windows Smart App Control** enabled, unsigned Flutter SDK
helper executables can be blocked with:

```
An Application Control policy or security policy has blocked execution.
```

This blocks shader compilation, `flutter test`, and APK builds. Fix it by
turning off Smart App Control in **Windows Security → App & browser control →
Smart App Control settings** (this may require a Windows reset to re-enable),
or run the build on a machine where the Flutter SDK is allowed. On an affected
machine, `flutter analyze` and the pure Dart tests invoked with `dart test`
still work.

### Speech stops immediately

- Confirm microphone permission in system settings.
- Install the offline speech pack for the chosen language.
- Try **Automatic (device default)** in Settings.
- Check that another app is not holding the microphone.

### Android build asks for SDK 37

`android/app/build.gradle.kts` sets `compileSdk = 37` because the current
`permission_handler_android` plugin compiles against it. Install platform 37
through Android Studio's SDK Manager if Gradle cannot download it.
