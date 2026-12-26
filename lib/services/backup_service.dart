import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'database_service.dart';

class BackupService {
  Future<String?> exportToJsonFile() async {
    final data = await DatabaseService.instance.exportBackupJson();
    final jsonStr = const JsonEncoder.withIndent('  ').convert(data);
    final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
    final fileName = 'lavexa_backup_$timestamp.json';
    final bytes = Uint8List.fromList(utf8.encode(jsonStr));

    final savedUri = await FilePicker.saveFile(
      dialogTitle: 'LAVEXA Backup',
      fileName: fileName,
      mimeType: 'application/json',
      bytes: bytes,
    );
    return savedUri?.toString();
  }

  Future<bool> importFromJsonFile() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: ['json'],
    );
    if (result.isEmpty) return false;
    final path = result.single.path;
    if (path == null) return false;

    final content = await File(path).readAsString();
    final decoded = jsonDecode(content) as Map<String, dynamic>;
    await DatabaseService.instance.importBackupJson(decoded);
    return true;
  }
}
