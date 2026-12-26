import 'dart:convert';
import 'dart:typed_data';

import 'package:cross_file/cross_file.dart';
import 'package:file_picker/file_picker.dart';
import 'package:share_plus/share_plus.dart';

import 'database.dart';
import 'models.dart';

/// ব্যাকআপ JSON রপ্তানি/আমদানি ও CSV রপ্তানি।
///
/// ফাইল শেয়ার share_plus 13.x, ফাইল বাছাই/সেভ file_picker 13.x দিয়ে
/// (pub.dev-এ যাচাই ২০২৬-১২-২৬)। লেখা কপি/পেস্টের বিকল্পও রাখা আছে।
abstract final class BackupService {
  static const _formatVersion = 1;

  static String _stamp() {
    final now = DateTime.now();
    String two(int n) => n.toString().padLeft(2, '0');
    return '${now.year}${two(now.month)}${two(now.day)}-'
        '${two(now.hour)}${two(now.minute)}';
  }

  static Future<String> exportJson() async {
    final tables = await AppDatabase.instance.exportAllTables();
    return const JsonEncoder.withIndent('  ').convert({
      'app': 'pocketkhata',
      'formatVersion': _formatVersion,
      'exportedAt': DateTime.now().toIso8601String(),
      'tables': tables,
    });
  }

  /// ব্যাকআপ ফেরত আনে। ভুল ফরম্যাট হলে FormatException।
  /// সতর্কতা: বর্তমান সব তথ্য মুছে ব্যাকআপের তথ্য বসবে।
  static Future<void> importJson(String text) async {
    final decoded = jsonDecode(text);
    if (decoded is! Map || decoded['app'] != 'pocketkhata') {
      throw const FormatException('এটি পকেটখাতার ব্যাকআপ নয়');
    }
    final rawTables = decoded['tables'];
    if (rawTables is! Map) {
      throw const FormatException('ব্যাকআপে তথ্য পাওয়া যায়নি');
    }
    final data = <String, List<Map<String, Object?>>>{};
    for (final table in AppDatabase.backupTables) {
      final rows = rawTables[table];
      data[table] = [
        if (rows is List)
          for (final row in rows)
            if (row is Map)
              row.map((k, v) => MapEntry(k.toString(), v as Object?)),
      ];
    }
    await AppDatabase.instance.importAllTables(data);
  }

  static String _csvCell(String value) =>
      '"${value.replaceAll('"', '""')}"';

  /// সব আয়-খরচের CSV (Excel-এ খোলা যায়)।
  static Future<String> exportTransactionsCsv() async {
    final db = AppDatabase.instance;
    final names = await db.categoryNames();
    final txs = await db.allTransactions();
    final buffer = StringBuffer('তারিখ,ধরন,ক্যাটাগরি,পরিমাণ (টাকা),নোট,উৎস\n');
    for (final tx in txs) {
      final date =
          '${tx.date.year}-${tx.date.month.toString().padLeft(2, '0')}-${tx.date.day.toString().padLeft(2, '0')}';
      buffer.writeln([
        date,
        tx.type == TxType.income ? 'আয়' : 'খরচ',
        _csvCell(names[tx.categoryId] ?? ''),
        (tx.amountPoisha / 100).toStringAsFixed(2),
        _csvCell(tx.note),
        tx.source,
      ].join(','));
    }
    return buffer.toString();
  }

  // ---- ফাইল শেয়ার / সেভ / বাছাই -------------------------------------

  static Future<void> _shareTextFile(
      String fileName, String text, String mimeType) async {
    final bytes = Uint8List.fromList(utf8.encode(text));
    await SharePlus.instance.share(
      ShareParams(
        files: [XFile.fromData(bytes, mimeType: mimeType)],
        fileNameOverrides: [fileName],
        subject: fileName,
      ),
    );
  }

  /// ব্যাকআপ JSON ফাইল আকারে শেয়ার (WhatsApp, Drive ইত্যাদিতে)।
  static Future<void> shareBackupFile() async {
    final json = await exportJson();
    await _shareTextFile(
        'pocketkhata-backup-${_stamp()}.json', json, 'application/json');
  }

  /// হিসাবের CSV ফাইল আকারে শেয়ার।
  static Future<void> shareCsvFile() async {
    final csv = await exportTransactionsCsv();
    await _shareTextFile(
        'pocketkhata-hisab-${_stamp()}.csv', csv, 'text/csv');
  }

  /// ব্যাকআপ ফাইল ফোনে সেভ করার জায়গা বেছে নেওয়া।
  /// সেভ হলে true, বাতিল করলে false।
  static Future<bool> saveBackupFile() async {
    final json = await exportJson();
    final uri = await FilePicker.saveFile(
      dialogTitle: 'ব্যাকআপ ফাইল সেভ করুন',
      fileName: 'pocketkhata-backup-${_stamp()}.json',
      bytes: Uint8List.fromList(utf8.encode(json)),
    );
    return uri != null;
  }

  /// ফাইল বেছে ব্যাকআপ ফেরত আনা।
  /// ফেরত এলে true, বাতিল করলে false। ভুল ফাইলে FormatException।
  /// সতর্কতা: বর্তমান সব তথ্য মুছে ব্যাকআপের তথ্য বসবে।
  static Future<bool> importBackupFromFile() async {
    final file = await FilePicker.pickFile(
      type: FileType.custom,
      allowedExtensions: ['json', 'txt'],
    );
    if (file == null) return false;
    final bytes = await file.readAsBytes();
    await importJson(utf8.decode(bytes));
    return true;
  }
}
