import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/backup_service.dart';
import '../state/app_state.dart';
import '../theme/app_theme.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final TextEditingController _kwController = TextEditingController();
  final BackupService _backup = BackupService();

  @override
  void dispose() {
    _kwController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final s = appState.strings;
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(s.settingsTitle)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Appearance, Font & Text Size
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.theme,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          )),
                  const SizedBox(height: 10),
                  SegmentedButton<AppThemeMode>(
                    segments: [
                      ButtonSegment(
                          value: AppThemeMode.light, label: Text(s.light)),
                      ButtonSegment(
                          value: AppThemeMode.sepia, label: Text(s.sepia)),
                      ButtonSegment(
                          value: AppThemeMode.dark, label: Text(s.dark)),
                    ],
                    selected: {appState.themeMode},
                    onSelectionChanged: (val) =>
                        appState.setThemeMode(val.first),
                  ),
                  const SizedBox(height: 18),
                  Text(s.font,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          )),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<AppFontPair>(
                    isExpanded: true,
                    initialValue: appState.fontPair,
                    items: AppFontPair.values
                        .map((f) => DropdownMenuItem(
                              value: f,
                              child: Text(
                                appState.isArabic ? f.labelAr : f.labelEn,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) appState.setFontPair(v);
                    },
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(s.textSize,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700)),
                      Text(
                        '${(appState.textScale * 100).round()}%',
                        style: TextStyle(
                          color: cs.primary,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      IconButton(
                        onPressed: () =>
                            appState.setTextScale(appState.textScale - 0.05),
                        icon: const Icon(Icons.text_decrease_outlined),
                      ),
                      Expanded(
                        child: Slider(
                          value: appState.textScale,
                          min: 0.85,
                          max: 1.40,
                          divisions: 11,
                          onChanged: (v) => appState.setTextScale(v),
                        ),
                      ),
                      IconButton(
                        onPressed: () =>
                            appState.setTextScale(appState.textScale + 0.05),
                        icon: const Icon(Icons.text_increase_outlined),
                      ),
                    ],
                  ),
                  Container(
                    width: double.infinity,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest.withValues(alpha: 0.6),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      s.textSizePreview,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            height: 1.5,
                          ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(s.language,
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700)),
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
                          style: Theme.of(context)
                              .textTheme
                              .titleMedium
                              ?.copyWith(fontWeight: FontWeight.w700)),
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

          // Keywords / Interests (automatically refreshes live Home feed on edit)
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(s.keywords,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          )),
                  const SizedBox(height: 6),
                  Text(
                    s.englishInterestsNote,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: cs.primary,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _kwController,
                          decoration: InputDecoration(
                            hintText: s.addKeyword,
                            isDense: true,
                          ),
                          onSubmitted: (_) {
                            appState.addKeyword(
                                _kwController.text, _kwController.text);
                            _kwController.clear();
                          },
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filledTonal(
                        onPressed: () {
                          appState.addKeyword(
                              _kwController.text, _kwController.text);
                          _kwController.clear();
                        },
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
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

          // Storage & JSON Backup/Restore
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(s.backupRestore,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w700,
                          )),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: OutlinedButton.icon(
                          onPressed: () => _backup.exportToJsonFile(),
                          icon: const Icon(Icons.upload_file_outlined),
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
                          icon: const Icon(Icons.download_outlined),
                          label: Text(s.importJson),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
                  TextButton.icon(
                    onPressed: () => _confirmDelete(context, appState, s),
                    icon: Icon(Icons.delete_outline, color: cs.error),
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
      ),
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
