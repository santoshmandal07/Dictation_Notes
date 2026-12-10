import '../models/dictation_status.dart';

abstract class SpeechRecognizer {
  Stream<SpeechStatusEvent> get statusStream;

  Stream<SpeechFailure> get failureStream;

  bool get isAvailable;

  bool get isListening;

  Future<bool> ensureInitialized();

  Future<bool> listen({
    required void Function(String words, bool isFinal) onResult,
    required void Function(double level) onSoundLevel,
    String? localeId,
    Duration? pauseFor,
    Duration? listenFor,
  });

  Future<void> stop();

  Future<void> cancel();

  Future<List<SpeechLocale>> locales();

  Future<void> dispose();
}
