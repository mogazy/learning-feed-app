import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/ai_models.dart';
import '../services/backup_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';

class MySpaceScreen extends StatefulWidget {
  const MySpaceScreen({super.key});

  @override
  State<MySpaceScreen> createState() => _MySpaceScreenState();
}

class _MySpaceScreenState extends State<MySpaceScreen> {
  final TextEditingController _apiKeyController = TextEditingController();
  final TextEditingController _kwController = TextEditingController();
  final BackupService _backup = BackupService();

  List<String> _availableModels = [];
  String? _selectedModel;
  bool _validatingKey = false;
  String? _keyStatusMsg;

  @override
  void initState() {
    super.initState();
    _loadProviderCredentials();
  }

  Future<void> _loadProviderCredentials() async {
    final appState = context.read<AppState>();
    final key = await appState.getApiKey(appState.activeProvider);
    final model = await appState.getSelectedModel(appState.activeProvider);
    if (!mounted) return;
    setState(() {
      _apiKeyController.text = key ?? '';
      _selectedModel = model;
      _keyStatusMsg = null;
    });
  }

  Future<void> _confirmKey() async {
    final appState = context.read<AppState>();
    setState(() {
      _validatingKey = true;
      _keyStatusMsg = null;
    });
    try {
      final models = await appState.validateAndSaveKey(
        appState.activeProvider,
        _apiKeyController.text,
      );
      if (!mounted) return;
      setState(() {
        _availableModels = models;
        _selectedModel = models.isNotEmpty ? models.first : null;
        _validatingKey = false;
        _keyStatusMsg = appState.isArabic
            ? 'تم التحقق وحفظ المفتاح بنجاح'
            : 'Key verified & saved';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _validatingKey = false;
        _keyStatusMsg = e.toString();
      });
    }
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    _kwController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final s = appState.strings;
    final cs = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        // Stats Card
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.stats, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceAround,
                  children: [
                    _StatTile(label: s.saved, value: '${appState.savedCount}'),
                    _StatTile(label: s.like, value: '${appState.likedCount}'),
                    _StatTile(label: s.viewed, value: '${appState.viewedCount}'),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Theme, Font & Language
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.theme, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 10),
                SegmentedButton<AppThemeMode>(
                  segments: [
                    ButtonSegment(value: AppThemeMode.light, label: Text(s.light)),
                    ButtonSegment(value: AppThemeMode.sepia, label: Text(s.sepia)),
                    ButtonSegment(value: AppThemeMode.dark, label: Text(s.dark)),
                  ],
                  selected: {appState.themeMode},
                  onSelectionChanged: (val) => appState.setThemeMode(val.first),
                ),
                const SizedBox(height: 16),
                Text(s.font, style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                DropdownButtonFormField<AppFontPair>(
                  initialValue: appState.fontPair,
                  decoration: const InputDecoration(border: OutlineInputBorder()),
                  items: AppFontPair.values
                      .map((f) => DropdownMenuItem(
                            value: f,
                            child: Text(appState.isArabic ? f.labelAr : f.labelEn),
                          ))
                      .toList(),
                  onChanged: (v) {
                    if (v != null) appState.setFontPair(v);
                  },
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(s.language,
                        style: Theme.of(context).textTheme.titleMedium),
                    SegmentedButton<bool>(
                      segments: const [
                        ButtonSegment(value: true, label: Text('العربية')),
                        ButtonSegment(value: false, label: Text('English')),
                      ],
                      selected: {appState.isArabic},
                      onSelectionChanged: (val) =>
                          appState.setLanguage(val.first),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(s.historyAutoClear,
                        style: Theme.of(context).textTheme.titleMedium),
                    DropdownButton<int>(
                      value: appState.historyAutoClearDays,
                      items: const [7, 30, 90]
                          .map((d) => DropdownMenuItem(
                                value: d,
                                child: Text('$d d'),
                              ))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) appState.setHistoryAutoClearDays(v);
                      },
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // AI Settings (BYOK)
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s.aiSettings,
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 10),
                SegmentedButton<AiProvider>(
                  segments: AiProvider.values
                      .map((p) => ButtonSegment(
                            value: p,
                            label: Text(p.displayName,
                                overflow: TextOverflow.ellipsis),
                          ))
                      .toList(),
                  selected: {appState.activeProvider},
                  onSelectionChanged: (val) async {
                    await appState.setActiveAiProvider(val.first);
                    await _loadProviderCredentials();
                  },
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _apiKeyController,
                  obscureText: true,
                  decoration: const InputDecoration(
                    labelText: 'API Key',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 10),
                FilledButton(
                  onPressed: _validatingKey ? null : _confirmKey,
                  child: _validatingKey
                      ? const SizedBox(
                          height: 18,
                          width: 18,
                          child: CircularProgressIndicator(strokeWidth: 2),
                        )
                      : Text(s.confirm),
                ),
                if (_keyStatusMsg != null) ...[
                  const SizedBox(height: 8),
                  Text(
                    _keyStatusMsg!,
                    style: TextStyle(color: cs.primary, fontSize: 13),
                  ),
                ],
                if (_availableModels.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _availableModels.contains(_selectedModel)
                        ? _selectedModel
                        : _availableModels.first,
                    decoration: const InputDecoration(
                      labelText: 'Model',
                      border: OutlineInputBorder(),
                    ),
                    items: _availableModels
                        .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                        .toList(),
                    onChanged: (m) {
                      if (m != null) {
                        setState(() => _selectedModel = m);
                        appState.saveSelectedModel(appState.activeProvider, m);
                      }
                    },
                  ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Keywords Manager
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(s.keywords,
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _kwController,
                        decoration: InputDecoration(
                          hintText: s.addKeyword,
                          border: const OutlineInputBorder(),
                          isDense: true,
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    FilledButton.tonal(
                      onPressed: () {
                        appState.addKeyword(
                            _kwController.text, _kwController.text);
                        _kwController.clear();
                      },
                      child: const Icon(Icons.add),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Wrap(
                  spacing: 8,
                  runSpacing: 6,
                  children: appState.keywords.map((kw) {
                    final label = appState.isArabic ? kw.termAr : kw.term;
                    return InputChip(
                      label: Text(
                        '$label (${kw.weight.toStringAsFixed(1)})',
                        style: TextStyle(
                          decoration:
                              kw.muted ? TextDecoration.lineThrough : null,
                        ),
                      ),
                      selected: !kw.muted,
                      onPressed: () => appState.toggleMuteKeyword(kw),
                      onDeleted: kw.id != null
                          ? () => appState.deleteKeyword(kw.id!)
                          : null,
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),

        // Backup & Restore + Storage & Delete
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(s.backupRestore,
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => _backup.exportToJsonFile(),
                        icon: const Icon(Icons.upload_file),
                        label: Text(s.exportJson),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          final ok = await _backup.importFromJsonFile();
                          if (ok && context.mounted) {
                            await appState.refreshData();
                          }
                        },
                        icon: const Icon(Icons.download),
                        label: Text(s.importJson),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                TextButton.icon(
                  onPressed: () => _confirmDelete(context, appState, s),
                  icon: Icon(Icons.delete_forever, color: cs.error),
                  label: Text(
                    s.storageAndDelete,
                    style: TextStyle(
                      color: cs.error,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 24),
      ],
    );
  }

  void _confirmDelete(BuildContext context, AppState appState, dynamic s) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(s.deleteConfirmTitle),
        content: Text(s.deleteConfirmBody),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text(s.cancel),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await appState.clearAllData();
            },
            child: Text(
              s.delete,
              style: TextStyle(color: Theme.of(context).colorScheme.error),
            ),
          ),
        ],
      ),
    );
  }
}

class _StatTile extends StatelessWidget {
  final String label;
  final String value;
  const _StatTile({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          value,
          style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                fontWeight: FontWeight.w800,
                color: Theme.of(context).colorScheme.primary,
              ),
        ),
        const SizedBox(height: 4),
        Text(label, style: Theme.of(context).textTheme.bodySmall),
      ],
    );
  }
}
