import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/ai_models.dart';
import '../state/app_state.dart';

class AiSettingsScreen extends StatefulWidget {
  const AiSettingsScreen({super.key});

  @override
  State<AiSettingsScreen> createState() => _AiSettingsScreenState();
}

class _AiSettingsScreenState extends State<AiSettingsScreen> {
  final TextEditingController _apiKeyController = TextEditingController();
  List<String> _availableModels = [];
  String? _selectedModel;
  bool _validatingKey = false;
  String? _keyStatusMsg;
  bool _isError = false;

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
      if (model != null && !_availableModels.contains(model)) {
        _availableModels = [model];
      }
      _keyStatusMsg = null;
      _isError = false;
    });
  }

  Future<void> _confirmKey() async {
    final appState = context.read<AppState>();
    setState(() {
      _validatingKey = true;
      _keyStatusMsg = null;
      _isError = false;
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
        _isError = false;
        _keyStatusMsg = appState.isArabic
            ? 'تم التحقق من المفتاح وحفظه (${models.length} نموذج نصي متاح)'
            : 'Key verified & saved (${models.length} text models available)';
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _validatingKey = false;
        _isError = true;
        _keyStatusMsg = e.toString();
      });
    }
  }

  @override
  void dispose() {
    _apiKeyController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final appState = context.watch<AppState>();
    final s = appState.strings;
    final cs = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(title: Text(s.aiAssistant)),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    s.aiSettings,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                  ),
                  const SizedBox(height: 14),
                  SegmentedButton<AiProvider>(
                    segments: AiProvider.values
                        .map((p) => ButtonSegment(
                              value: p,
                              label: Text(
                                p.displayName,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ))
                        .toList(),
                    selected: {appState.activeProvider},
                    onSelectionChanged: (val) async {
                      await appState.setActiveAiProvider(val.first);
                      await _loadProviderCredentials();
                    },
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _apiKeyController,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'API Key',
                    ),
                  ),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _validatingKey ? null : _confirmKey,
                    style: FilledButton.styleFrom(
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    child: _validatingKey
                        ? const SizedBox(
                            height: 18,
                            width: 18,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : Text(s.confirm),
                  ),
                  if (_keyStatusMsg != null) ...[
                    const SizedBox(height: 10),
                    Text(
                      _keyStatusMsg!,
                      style: TextStyle(
                        color: _isError ? cs.error : cs.primary,
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                  if (_availableModels.isNotEmpty) ...[
                    const SizedBox(height: 16),
                    DropdownButtonFormField<String>(
                      isExpanded: true,
                      initialValue: _availableModels.contains(_selectedModel)
                          ? _selectedModel
                          : _availableModels.first,
                      decoration: const InputDecoration(
                        labelText: 'Model',
                      ),
                      items: _availableModels
                          .map(
                            (m) => DropdownMenuItem(
                              value: m,
                              child: Text(
                                m,
                                overflow: TextOverflow.ellipsis,
                                maxLines: 1,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (m) {
                        if (m != null) {
                          setState(() => _selectedModel = m);
                          appState.saveSelectedModel(
                              appState.activeProvider, m);
                        }
                      },
                    ),
                  ],
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
