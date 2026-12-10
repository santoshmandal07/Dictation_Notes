import 'package:intl/intl.dart';

class AppDateFormats {
  const AppDateFormats._();

  static final DateFormat _full = DateFormat('EEE, MMM d, yyyy • h:mm a');
  static final DateFormat _short = DateFormat('MMM d • h:mm a');
  static final DateFormat _dayHeader = DateFormat('EEEE, MMMM d, yyyy');

  static String full(DateTime value) => _full.format(value.toLocal());

  static String short(DateTime value) => _short.format(value.toLocal());

  static String dayHeader(DateTime value) =>
      _dayHeader.format(value.toLocal());

  static String duration(Duration duration) {
    final int totalSeconds = duration.inSeconds;
    final int hours = totalSeconds ~/ 3600;
    final int minutes = (totalSeconds % 3600) ~/ 60;
    final int seconds = totalSeconds % 60;
    if (hours > 0) {
      return '${hours}h ${minutes.toString().padLeft(2, '0')}m';
    }
    return '${minutes}m ${seconds.toString().padLeft(2, '0')}s';
  }

  static String stopwatch(Duration duration) {
    final int hours = duration.inHours;
    final int minutes = duration.inMinutes.remainder(60);
    final int seconds = duration.inSeconds.remainder(60);
    final String base =
        '${minutes.toString().padLeft(2, '0')}:${seconds.toString().padLeft(2, '0')}';
    if (hours > 0) {
      return '${hours.toString().padLeft(2, '0')}:$base';
    }
    return base;
  }

  static String safeFileSegment(String value) {
    final String cleaned = value
        .trim()
        .replaceAll(RegExp(r'[^A-Za-z0-9 _-]'), '')
        .replaceAll(RegExp(r'\s+'), '_');
    if (cleaned.isEmpty) {
      return 'dictation_notes';
    }
    return cleaned.length > 48 ? cleaned.substring(0, 48) : cleaned;
  }
}
