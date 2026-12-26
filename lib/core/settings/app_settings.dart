import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/material.dart';

import '../../data/database.dart';
import '../utils/bangla_number.dart';

/// অ্যাপের সেটিংস: থিম, অঙ্কের ধরন, PIN ও ফিঙ্গারপ্রিন্ট লক।
/// ডেটাবেসের settings টেবিলে থাকে।
class AppSettings extends ChangeNotifier {
  AppSettings._();
  static final AppSettings instance = AppSettings._();

  ThemeMode themeMode = ThemeMode.system;
  bool banglaDigits = true;
  bool pinEnabled = false;
  bool fingerprintEnabled = false;
  String? _pinHash;

  /// PIN বা ফিঙ্গারপ্রিন্ট, যেকোনো লক চালু থাকলে অ্যাপ খুলতে যাচাই লাগবে।
  bool get lockEnabled => pinEnabled || fingerprintEnabled;

  Future<void> load() async {
    final db = AppDatabase.instance;
    final theme = await db.setting('theme_mode');
    themeMode = switch (theme) {
      'light' => ThemeMode.light,
      'dark' => ThemeMode.dark,
      _ => ThemeMode.system,
    };
    banglaDigits = (await db.setting('bangla_digits')) != '0';
    useBanglaDigits = banglaDigits;
    pinEnabled = (await db.setting('pin_enabled')) == '1';
    fingerprintEnabled = (await db.setting('fingerprint_enabled')) == '1';
    _pinHash = await db.setting('pin_hash');
    notifyListeners();
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    themeMode = mode;
    notifyListeners();
    await AppDatabase.instance.setSetting('theme_mode', mode.name);
  }

  Future<void> setBanglaDigits(bool value) async {
    banglaDigits = value;
    useBanglaDigits = value;
    notifyListeners();
    await AppDatabase.instance.setSetting('bangla_digits', value ? '1' : '0');
  }

  // ---- PIN হ্যাশ -------------------------------------------------------
  // নতুন ফরম্যাট (v2): v2:<salt hex>:<iteration>:<SHA-256 hex>
  // প্রতিটি PIN-এর জন্য আলাদা এলোমেলো salt, আর হ্যাশ অনেকবার ঘোরানো
  // (iterated) যাতে চুরি হওয়া ডেটাবেস থেকে PIN অনুমান কঠিন হয়।
  // PIN কখনো সরাসরি সংরক্ষণ হয় না।
  static const _pinIterations = 60000;

  static String _hashV2(String pin, String saltHex, int iterations) {
    List<int> bytes = utf8.encode('pocketkhata:$saltHex:$pin');
    for (var i = 0; i < iterations; i++) {
      bytes = sha256.convert(bytes).bytes;
    }
    return bytes.map((b) => b.toRadixString(16).padLeft(2, '0')).join();
  }

  static String _newPinHash(String pin) {
    final random = Random.secure();
    final salt = List<int>.generate(16, (_) => random.nextInt(256))
        .map((b) => b.toRadixString(16).padLeft(2, '0'))
        .join();
    return 'v2:$salt:$_pinIterations:${_hashV2(pin, salt, _pinIterations)}';
  }

  /// পুরনো (v1, হালকা FNV) হ্যাশ — শুধু migration-এর জন্য রাখা।
  static String _legacyHashPin(String pin) {
    var hash = 0x811c9dc5;
    for (final unit in 'pocketkhata:$pin'.codeUnits) {
      hash ^= unit;
      hash = (hash * 0x01000193) & 0xFFFFFFFF;
    }
    return hash.toRadixString(16);
  }

  /// PIN মিললে true। পুরনো ফরম্যাটের হ্যাশ থাকলে সঠিক PIN দেওয়ার
  /// সঙ্গে সঙ্গে নতুন শক্ত হ্যাশে বদলে সংরক্ষণ করা হয় (migration)।
  Future<bool> checkPin(String pin) async {
    final stored = _pinHash;
    if (stored == null || stored.isEmpty) return false;
    if (stored.startsWith('v2:')) {
      final parts = stored.split(':');
      if (parts.length != 4) return false;
      final iterations = int.tryParse(parts[2]) ?? _pinIterations;
      return _hashV2(pin, parts[1], iterations) == parts[3];
    }
    // পুরনো ফরম্যাট: মিললে নতুন ফরম্যাটে তুলে নেওয়া হয়।
    if (stored == _legacyHashPin(pin)) {
      _pinHash = _newPinHash(pin);
      await AppDatabase.instance.setSetting('pin_hash', _pinHash!);
      return true;
    }
    return false;
  }

  Future<void> setPin(String pin) async {
    _pinHash = _newPinHash(pin);
    pinEnabled = true;
    notifyListeners();
    final db = AppDatabase.instance;
    await db.setSetting('pin_hash', _pinHash!);
    await db.setSetting('pin_enabled', '1');
  }

  Future<void> disablePin() async {
    pinEnabled = false;
    fingerprintEnabled = false;
    _pinHash = null;
    notifyListeners();
    final db = AppDatabase.instance;
    await db.setSetting('pin_enabled', '0');
    await db.setSetting('fingerprint_enabled', '0');
    await db.setSetting('pin_hash', '');
  }

  Future<void> setFingerprintEnabled(bool value) async {
    fingerprintEnabled = value;
    notifyListeners();
    await AppDatabase.instance
        .setSetting('fingerprint_enabled', value ? '1' : '0');
  }
}
