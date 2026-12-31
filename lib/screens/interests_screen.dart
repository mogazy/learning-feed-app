import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../state/app_state.dart';

class InterestsScreen extends StatefulWidget {
  const InterestsScreen({super.key});

  @override
  State<InterestsScreen> createState() => _InterestsScreenState();
}

class _InterestsScreenState extends State<InterestsScreen> {
  final TextEditingController _kwController = TextEditingController();

  @override
  void dispose() {
    _kwController.dispose();
    super.dispose();
  }

  void _addKeyword(AppState appState) {
    final text = _kwController.text.trim();
    if (text.isEmpty) return;
    appState.addKeyword(text, text);
    _kwController.clear();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final s = appState.strings;
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Text(appState.isArabic ? 'الاهتمامات' : 'Interests'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    s.keywords,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    s.englishInterestsNote,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: cs.primary,
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _kwController,
                          decoration: InputDecoration(
                            hintText: s.addKeyword,
                            isDense: true,
                          ),
                          onSubmitted: (_) => _addKeyword(appState),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton.filledTonal(
                        onPressed: () => _addKeyword(appState),
                        icon: const Icon(Icons.add),
                      ),
                    ],
                  ),
                  const SizedBox(height: 14),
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
        ],
      ),
    );
  }
}
