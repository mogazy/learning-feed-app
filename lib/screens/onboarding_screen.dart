import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../services/backup_service.dart';
import '../state/app_state.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  int _step = 0;
  final TextEditingController _customController = TextEditingController();
  final Set<String> _selected = {};
  final BackupService _backup = BackupService();
  bool _submitting = false;

  static const List<(String, String)> _suggestedTopics = [
    ('Artificial Intelligence', 'الذكاء الاصطناعي'),
    ('Neuroscience', 'علم الأعصاب'),
    ('Quantum Physics', 'الفيزياء الكمومية'),
    ('Philosophy', 'الفلسفة'),
    ('Software Engineering', 'هندسة البرمجيات'),
    ('Cognitive Psychology', 'علم النفس المعرفي'),
    ('Astrophysics', 'الفيزياء الفلكية'),
    ('History of Science', 'تاريخ العلوم'),
  ];

  @override
  void dispose() {
    _customController.dispose();
    super.dispose();
  }

  void _addCustom() {
    final text = _customController.text.trim();
    if (text.isEmpty) return;
    setState(() {
      _selected.add(text);
      _customController.clear();
    });
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final s = appState.strings;
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: _step == 0
              ? Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Center(
                      child: Image.asset(
                        'assets/images/app_logo.png',
                        height: 96,
                        fit: BoxFit.contain,
                      ),
                    ),
                    const SizedBox(height: 20),
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 34, maxWidth: 180),
                        child: Image.asset(
                          'assets/images/app_wordmark.png',
                          fit: BoxFit.contain,
                          color: cs.brightness == Brightness.dark
                              ? const Color(0xFFEDE9FE)
                              : null,
                        ),
                      ),
                    ),
                    const SizedBox(height: 28),
                    Text(
                      'مرحباً بك في LAVEXA',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Lavender Supply',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: cs.onSurfaceVariant,
                            fontWeight: FontWeight.w600,
                            letterSpacing: 0.4,
                          ),
                    ),
                    const SizedBox(height: 24),
                    Text(
                      'اختر اللغة / Choose Language',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    const SizedBox(height: 18),
                    FilledButton(
                      onPressed: () async {
                        await appState.setLanguage(true);
                        setState(() => _step = 1);
                      },
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text(
                        'عربية',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                    ),
                    const SizedBox(height: 12),
                    OutlinedButton(
                      onPressed: () async {
                        await appState.setLanguage(false);
                        setState(() => _step = 1);
                      },
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: const Text(
                        'English',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                      ),
                    ),
                  ],
                )
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: 16),
                    Text(
                      s.pickInterestsTitle,
                      style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                            fontWeight: FontWeight.w800,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      s.pickInterestsSubtitle,
                      style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                            color: cs.onSurfaceVariant,
                            height: 1.5,
                          ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 8,
                      ),
                      decoration: BoxDecoration(
                        color: cs.primary.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: cs.primary.withValues(alpha: 0.22),
                        ),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline_rounded,
                            size: 16,
                            color: cs.primary,
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              s.englishInterestsNote,
                              style: Theme.of(context)
                                  .textTheme
                                  .bodySmall
                                  ?.copyWith(
                                    color: cs.primary,
                                    fontWeight: FontWeight.w600,
                                  ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _customController,
                            onSubmitted: (_) => _addCustom(),
                            decoration: InputDecoration(
                              hintText: s.customInterestHint,
                              isDense: true,
                            ),
                          ),
                        ),
                        const SizedBox(width: 8),
                        IconButton.filledTonal(
                          onPressed: _addCustom,
                          icon: const Icon(Icons.add),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: SingleChildScrollView(
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          children: [
                            ..._suggestedTopics.map((pair) {
                              final key = pair.$1;
                              final label = appState.isArabic ? pair.$2 : pair.$1;
                              final isSelected = _selected.contains(key);
                              return FilterChip(
                                label: Text(label),
                                selected: isSelected,
                                onSelected: (val) {
                                  setState(() {
                                    if (val) {
                                      _selected.add(key);
                                    } else {
                                      _selected.remove(key);
                                    }
                                  });
                                },
                              );
                            }),
                            ..._selected
                                .where((t) => !_suggestedTopics.any((p) => p.$1 == t))
                                .map((custom) => InputChip(
                                      label: Text(custom),
                                      selected: true,
                                      onDeleted: () =>
                                          setState(() => _selected.remove(custom)),
                                    )),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton(
                      onPressed: _submitting
                          ? null
                          : () async {
                              if (_selected.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(content: Text(s.pickAtLeastOne)),
                                );
                                return;
                              }
                              setState(() => _submitting = true);
                              await appState.completeOnboardingWithInterests(
                                _selected.toList(),
                              );
                            },
                      style: FilledButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 15),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      child: _submitting
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(
                              s.start,
                              style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: _submitting
                          ? null
                          : () => _restoreFromBackup(appState),
                      icon: const Icon(Icons.restore_outlined),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 13),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                      ),
                      label: Text(
                        appState.isArabic
                            ? 'استعادة البيانات من نسخة احتياطية'
                            : 'Restore from backup file',
                      ),
                    ),
                  ],
                ),
        ),
      ),
    );
  }

  Future<void> _restoreFromBackup(AppState appState) async {
    if (_submitting) return;
    setState(() => _submitting = true);
    try {
      final ok = await _backup.importFromJsonFile();
      if (!mounted) return;
      if (ok) {
        await appState.refreshData();
        final existing = appState.keywords.map((k) => k.term).toList();
        if (existing.isNotEmpty) {
          await appState.completeOnboardingWithInterests(existing);
        } else {
          await appState.completeOnboardingWithInterests([
            appState.isArabic ? 'الذكاء الاصطناعي' : 'Artificial Intelligence',
          ]);
        }
      } else {
        setState(() => _submitting = false);
      }
    } catch (_) {
      if (mounted) {
        setState(() => _submitting = false);
      }
    }
  }
}
