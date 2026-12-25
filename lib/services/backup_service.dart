import 'dart:convert';
import 'dart:io';
import 'package:file_picker/file_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';
import 'database_service.dart';

class BackupService {
  Future<String> exportToJsonFile() async {
    final data = await DatabaseService.instance.exportBackupJson();
    final jsonStr = const JsonEncoder.withIndent('  ').convert(data);
    final dir = await getTemporaryDirectory();
    final timestamp = DateTime.now().toIso8601String().replaceAll(':', '-');
    final file = File('${dir.path}/lavexa_backup_$timestamp.json');
    await file.writeAsString(jsonStr, flush: true);

    await SharePlus.instance.share(
      ShareParams(
        files: [XFile(file.path)],
        subject: 'LAVEXA Backup',
      ),
    );
    return file.path;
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
