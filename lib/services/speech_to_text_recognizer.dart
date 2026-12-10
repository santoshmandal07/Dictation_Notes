import 'dart:async';

import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import '../models/dictation_status.dart';
import 'speech_recognizer.dart';

class SpeechToTextRecognizer implements SpeechRecognizer {
  SpeechToTextRecognizer({SpeechToText? speech})
      : _speech = speech ?? SpeechToText();

  final SpeechToText _speech;
  final StreamController<SpeechStatusEvent> _statusController =
      StreamController<SpeechStatusEvent>.broadcast(sync: true);
  final StreamController<SpeechFailure> _failureController =
      StreamController<SpeechFailure>.broadcast(sync: true);

  bool _available = false;
  Future<bool>? _initialization;
  bool _disposed = false;

  @override
  Stream<SpeechStatusEvent> get statusStream => _statusController.stream;

  @override
  Stream<SpeechFailure> get failureStream => _failureController.stream;

  @override
  bool get isAvailable => _available;

  @override
  bool get isListening => _speech.isListening;

  @override
  Future<bool> ensureInitialized() {
    return _initialization ??= _initialize();
  }

  Future<bool> _initialize() async {
    try {
      _available = await _speech.initialize(
        onStatus: _handleStatus,
        onError: _handleError,
        debugLogging: false,
      );
      if (!_available) {
        _emitFailure(
          const SpeechFailure(
            code: 'error_speech_unavailable',
            permanent: true,
            message:
                'Speech recognition is unavailable. Install an offline speech '
                'pack and check microphone permissions.',
          ),
        );
      }
      return _available;
    } catch (error) {
      _available = false;
      _emitFailure(
        SpeechFailure(
          code: 'error_initialization',
          permanent: true,
          message: 'Speech recognition could not start: $error',
        ),
      );
      return false;
    }
  }

  void _handleStatus(String status) {
    if (_disposed) {
      return;
    }
    switch (status) {
      case 'listening':
        _statusController.add(SpeechStatusEvent.listening);
        break;
      case 'notListening':
        _statusController.add(SpeechStatusEvent.notListening);
        break;
      case 'done':
        _statusController.add(SpeechStatusEvent.done);
        break;
      default:
        break;
    }
  }

  void _handleError(SpeechRecognitionError error) {
    _emitFailure(
      SpeechFailure(
        code: error.errorMsg,
        permanent: error.permanent,
      ),
    );
  }

  void _emitFailure(SpeechFailure failure) {
    if (_disposed || _failureController.isClosed) {
      return;
    }
    _failureController.add(failure);
  }

  @override
  Future<bool> listen({
    required void Function(String words, bool isFinal) onResult,
    required void Function(double level) onSoundLevel,
    String? localeId,
    Duration? pauseFor,
    Duration? listenFor,
  }) async {
    if (!await ensureInitialized()) {
      return false;
    }
    try {
      await _speech.listen(
        onResult: (SpeechRecognitionResult result) {
          onResult(result.recognizedWords, result.finalResult);
        },
        onSoundLevelChange: onSoundLevel,
        listenOptions: SpeechListenOptions(
          partialResults: true,
          cancelOnError: false,
          listenMode: ListenMode.dictation,
          pauseFor: pauseFor ?? const Duration(seconds: 5),
          listenFor: listenFor ?? const Duration(minutes: 5),
          autoPunctuation: true,
          localeId: localeId,
        ),
      );
      return true;
    } catch (error) {
      _emitFailure(
        SpeechFailure(
          code: 'error_listen_failed',
          permanent: false,
          message: 'Could not start listening: $error',
        ),
      );
      return false;
    }
  }

  @override
  Future<void> stop() async {
    try {
      await _speech.stop();
    } catch (_) {
      return;
    }
  }

  @override
  Future<void> cancel() async {
    try {
      await _speech.cancel();
    } catch (_) {
      return;
    }
  }

  @override
  Future<List<SpeechLocale>> locales() async {
    if (!await ensureInitialized()) {
      return const <SpeechLocale>[];
    }
    try {
      final List<LocaleName> names = await _speech.locales();
      return names
          .map(
            (LocaleName locale) => SpeechLocale(
              id: locale.localeId,
              name: locale.name,
            ),
          )
          .toList(growable: false);
    } catch (_) {
      return const <SpeechLocale>[];
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) {
      return;
    }
    _disposed = true;
    await _statusController.close();
    await _failureController.close();
  }
}
