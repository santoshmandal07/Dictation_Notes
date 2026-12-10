import 'package:material_ui/material_ui.dart';

class PermissionDialog extends StatelessWidget {
  const PermissionDialog({
    super.key,
    required this.permanent,
    this.title = 'Microphone access needed',
  });

  final bool permanent;
  final String title;

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(title),
      content: Text(
        permanent
            ? 'Microphone access is blocked. Open the app settings and allow '
                'the microphone, then try dictation again.'
            : 'Dictation Notes needs the microphone to turn speech into notes. '
                'Allow microphone access when prompted.',
      ),
      actions: <Widget>[
        TextButton(
          onPressed: () => Navigator.of(context).pop(false),
          child: const Text('Not now'),
        ),
        FilledButton(
          onPressed: () => Navigator.of(context).pop(true),
          child: Text(permanent ? 'Open settings' : 'Try again'),
        ),
      ],
    );
  }
}

Future<bool> showPermissionDialog(
  BuildContext context, {
  required bool permanent,
}) async {
  final bool? result = await showDialog<bool>(
    context: context,
    builder: (BuildContext context) => PermissionDialog(permanent: permanent),
  );
  return result ?? false;
}
