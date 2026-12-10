import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../controllers/settings_controller.dart';
import '../core/app_constants.dart';
import '../models/dictation_status.dart';
import '../services/permission_service.dart';
import '../services/speech_recognizer.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final TextEditingController _baseUrlController;
  late final TextEditingController _modelController;
  final TextEditingController _apiKeyController = TextEditingController();
  late double _fontScale;

  List<SpeechLocale> _locales = <SpeechLocale>[];
  bool _loadingLocales = true;
  bool _savingLlm = false;
  bool _obscureKey = true;

  @override
  void initState() {
    super.initState();
    final SettingsController settings = context.read<SettingsController>();
    _fontScale = settings.settings.fontScale;
    _baseUrlController =
        TextEditingController(text: settings.settings.llmBaseUrl);
    _modelController = TextEditingController(text: settings.settings.llmModel);
    _loadLocales();
  }

  @override
  void dispose() {
    _baseUrlController.dispose();
    _modelController.dispose();
    _apiKeyController.dispose();
    super.dispose();
  }

  Future<void> _loadLocales() async {
    setState(() => _loadingLocales = true);
    final List<SpeechLocale> locales =
        await context.read<SpeechRecognizer>().locales();
    if (!mounted) {
      return;
    }
    setState(() {
      _locales = locales;
      _loadingLocales = false;
    });
  }

  Future<void> _saveLlm() async {
    final String baseUrl = _baseUrlController.text.trim();
    final String model = _modelController.text.trim();
    final Uri? uri = Uri.tryParse(baseUrl);
    if (uri == null ||
        !(uri.scheme == 'https' || uri.scheme == 'http') ||
        !uri.hasAuthority) {
      _showSnack('Enter a valid chat completions URL.');
      return;
    }
    if (model.isEmpty) {
      _showSnack('Enter a model name.');
      return;
    }
    setState(() => _savingLlm = true);
    try {
      final String key = _apiKeyController.text;
      await context.read<SettingsController>().saveLlmSettings(
            baseUrl: baseUrl,
            model: model,
            apiKey: key.trim().isEmpty ? null : key,
          );
      if (!mounted) {
        return;
      }
      _apiKeyController.clear();
      _showSnack('Cleanup settings saved.');
    } catch (error) {
      _showSnack('Could not save cleanup settings: $error');
    } finally {
      if (mounted) {
        setState(() => _savingLlm = false);
      }
    }
  }

  Future<void> _clearApiKey() async {
    final bool? confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) => AlertDialog(
        title: const Text('Remove API key?'),
        content: const Text(
          'AI cleanup will be unavailable until you add another key.',
        ),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(context).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(context).pop(true),
            child: const Text('Remove'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) {
      return;
    }
    await context.read<SettingsController>().clearApiKey();
    if (mounted) {
      _showSnack('API key removed.');
    }
  }

  Future<void> _requestBluetooth() async {
    final bool granted =
        await context.read<PermissionService>().requestBluetoothIfNeeded();
    if (mounted) {
      _showSnack(
        granted
            ? 'Bluetooth permission is available.'
            : 'Bluetooth permission was not granted. Wired or built-in '
                'microphones still work.',
      );
    }
  }

  Future<void> _openSystemSettings() async {
    await context.read<PermissionService>().openSettings();
  }

  void _showSnack(String message) {
    if (!mounted) {
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    final SettingsController controller =
        context.watch<SettingsController>();
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final String selectedLocale = _locales.any(
      (SpeechLocale locale) => locale.id == controller.settings.localeId,
    )
        ? controller.settings.localeId!
        : 'auto';

    return Scaffold(
      appBar: AppBar(title: const Text('Settings')),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 32),
          children: <Widget>[
            _Section(
              title: 'Reading comfort',
              subtitle: 'Make the transcript easier to read from a podium or '
                  'across the room.',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Row(
                    children: <Widget>[
                      const Icon(Icons.text_fields_rounded, size: 18),
                      const SizedBox(width: 8),
                      const Text(
                        'Transcript text size',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                      const Spacer(),
                      Text(
                        '${_fontScale.round()} pt',
                        style: theme.textTheme.labelLarge?.copyWith(
                          color: scheme.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  Slider(
                    value: _fontScale.clamp(
                      AppConstants.minFontScale,
                      AppConstants.maxFontScale,
                    ),
                    min: AppConstants.minFontScale,
                    max: AppConstants.maxFontScale,
                    divisions: 16,
                    label: '${_fontScale.round()} pt',
                    onChanged: (double value) =>
                        setState(() => _fontScale = value),
                    onChangeEnd: controller.setFontScale,
                  ),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: scheme.primary.withValues(alpha: 0.06),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Text(
                      'The lesson begins with a short review of yesterday’s '
                      'work, then we move on to fractions.',
                      style: TextStyle(
                        fontSize: _fontScale,
                        height: 1.45,
                        color: scheme.onSurface,
                      ),
                    ),
                  ),
                  const SizedBox(height: 14),
                  Text(
                    'Appearance',
                    style: theme.textTheme.labelLarge?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    children: <Widget>[
                      for (int index = 0; index < 3; index++)
                        ChoiceChip(
                          label: Text(
                            const <String>['System', 'Light', 'Dark'][index],
                          ),
                          selected: controller.settings.themeMode == index,
                          onSelected: (_) => controller.setThemeMode(index),
                        ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    value: controller.settings.autoScroll,
                    onChanged: controller.setAutoScroll,
                    title: const Text('Auto-scroll transcript'),
                    subtitle: const Text(
                      'Follow new lines automatically while dictating.',
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _Section(
              title: 'Dictation language',
              subtitle:
                  'Choose the recognition language. Offline speech packs are '
                  'managed by the device, not this app.',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  if (_loadingLocales)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 8),
                      child: LinearProgressIndicator(minHeight: 3),
                    )
                  else
                    DropdownButtonFormField<String>(
                      initialValue: selectedLocale,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Speech language',
                        prefixIcon: Icon(Icons.language_rounded),
                      ),
                      items: <DropdownMenuItem<String>>[
                        const DropdownMenuItem<String>(
                          value: 'auto',
                          child: Text('Automatic (device default)'),
                        ),
                        for (final SpeechLocale locale in _locales)
                          DropdownMenuItem<String>(
                            value: locale.id,
                            child: Text(
                              locale.name,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                      ],
                      onChanged: (String? value) {
                        controller.setLocaleId(
                          value == null || value == 'auto' ? null : value,
                        );
                      },
                    ),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Expanded(
                        child: Text(
                          _locales.isEmpty && !_loadingLocales
                              ? 'No speech languages were reported. Check the '
                                  'device speech settings and offline packs.'
                              : 'Tip: install the matching offline speech pack '
                                  'for reliable dictation without a network.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                            height: 1.35,
                          ),
                        ),
                      ),
                      IconButton(
                        onPressed: _loadingLocales ? null : _loadLocales,
                        tooltip: 'Refresh languages',
                        icon: const Icon(Icons.refresh_rounded),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _Section(
              title: 'Microphone & Bluetooth',
              subtitle: 'Dictation Notes records only while a session is '
                  'listening. Audio is handled by the system speech service.',
              child: Column(
                children: <Widget>[
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.mic_none_rounded),
                    title: const Text('Microphone permission'),
                    subtitle: const Text(
                      'Review or change microphone access in system settings.',
                    ),
                    trailing: const Icon(Icons.open_in_new_rounded, size: 18),
                    onTap: _openSystemSettings,
                  ),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.bluetooth_rounded),
                    title: const Text('Bluetooth headset'),
                    subtitle: const Text(
                      'Allow nearby headset microphones on Android devices.',
                    ),
                    trailing: const Icon(Icons.chevron_right_rounded),
                    onTap: _requestBluetooth,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _Section(
              title: 'AI cleanup (optional)',
              subtitle:
                  'Fix punctuation and paragraphing with any OpenAI-compatible '
                  'chat completions endpoint. Notes are only sent when you tap '
                  'Clean up with AI.',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  TextField(
                    controller: _baseUrlController,
                    keyboardType: TextInputType.url,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: const InputDecoration(
                      labelText: 'Chat completions URL',
                      hintText: 'https://api.openai.com/v1/chat/completions',
                      prefixIcon: Icon(Icons.link_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _modelController,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: const InputDecoration(
                      labelText: 'Model',
                      hintText: AppConstants.defaultLlmModel,
                      prefixIcon: Icon(Icons.memory_rounded),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: _apiKeyController,
                    obscureText: _obscureKey,
                    autocorrect: false,
                    enableSuggestions: false,
                    decoration: InputDecoration(
                      labelText:
                          controller.settings.hasApiKey ? 'Replace API key' : 'API key',
                      hintText: controller.settings.hasApiKey
                          ? 'A key is already saved'
                          : 'sk-…',
                      prefixIcon: const Icon(Icons.key_rounded),
                      suffixIcon: IconButton(
                        tooltip:
                            _obscureKey ? 'Show key' : 'Hide key',
                        onPressed: () =>
                            setState(() => _obscureKey = !_obscureKey),
                        icon: Icon(
                          _obscureKey
                              ? Icons.visibility_outlined
                              : Icons.visibility_off_outlined,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: <Widget>[
                      Icon(
                        controller.settings.hasApiKey
                            ? Icons.lock_rounded
                            : Icons.lock_open_rounded,
                        size: 15,
                        color: scheme.onSurfaceVariant,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          controller.settings.hasApiKey
                              ? 'A key is stored securely on this device.'
                              : 'No key saved yet.',
                          style: theme.textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                        ),
                      ),
                      if (controller.settings.hasApiKey)
                        TextButton(
                          onPressed: _clearApiKey,
                          child: const Text('Remove key'),
                        ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      onPressed: _savingLlm ? null : _saveLlm,
                      icon: _savingLlm
                          ? const SizedBox(
                              width: 16,
                              height: 16,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.save_outlined),
                      label: Text(
                        _savingLlm ? 'Saving…' : 'Save cleanup settings',
                      ),
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'The API key is kept in the device secure storage and is '
                    'never logged. Cleanup sends the transcript text to the '
                    'endpoint you choose.',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: scheme.onSurfaceVariant,
                      height: 1.35,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            _Section(
              title: 'About',
              subtitle: '${AppConstants.appName} 1.0.0',
              child: Text(
                'A focused classroom dictation notebook. Speech recognition '
                'uses the device service; transcripts, review flags, and '
                'settings stay local unless you export or run AI cleanup.',
                style: theme.textTheme.bodyMedium?.copyWith(
                  color: scheme.onSurfaceVariant,
                  height: 1.45,
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  const _Section({
    required this.title,
    required this.subtitle,
    required this.child,
  });

  final String title;
  final String subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final ThemeData theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: theme.colorScheme.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: theme.colorScheme.outlineVariant.withValues(alpha: 0.7),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            title,
            style: theme.textTheme.titleMedium?.copyWith(
              fontWeight: FontWeight.w700,
              letterSpacing: -0.2,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            subtitle,
            style: theme.textTheme.bodySmall?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
              height: 1.35,
            ),
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }
}
