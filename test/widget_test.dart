import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:dictation_notes/core/app_theme.dart';
import 'package:dictation_notes/widgets/empty_state.dart';

void main() {
  testWidgets('empty state shows title, message, and icon', (
    WidgetTester tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        home: const Scaffold(
          body: EmptyState(
            icon: Icons.mic_rounded,
            title: 'Ready when you are',
            message: 'Speak naturally to capture notes.',
          ),
        ),
      ),
    );

    expect(find.text('Ready when you are'), findsOneWidget);
    expect(find.text('Speak naturally to capture notes.'), findsOneWidget);
    expect(find.byIcon(Icons.mic_rounded), findsOneWidget);
  });
}
