import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../models/ai_models.dart';

class SecureStorageService {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(),
  );

  String _keyName(AiProvider provider) => 'ai_api_key_${provider.name}';
  String _modelName(AiProvider provider) => 'ai_model_${provider.name}';

  Future<void> saveApiKey(AiProvider provider, String apiKey) async {
    await _storage.write(key: _keyName(provider), value: apiKey.trim());
  }

  Future<String?> getApiKey(AiProvider provider) async {
    final val = await _storage.read(key: _keyName(provider));
    if (val == null || val.trim().isEmpty) return null;
    return val.trim();
  }

  Future<void> deleteApiKey(AiProvider provider) async {
    await _storage.delete(key: _keyName(provider));
    await _storage.delete(key: _modelName(provider));
  }

  Future<void> saveSelectedModel(AiProvider provider, String modelId) async {
    await _storage.write(key: _modelName(provider), value: modelId);
  }

  Future<String?> getSelectedModel(AiProvider provider) async {
    return _storage.read(key: _modelName(provider));
  }

  Future<void> clearAllKeys() async {
    for (final p in AiProvider.values) {
      await deleteApiKey(p);
    }
  }
}
