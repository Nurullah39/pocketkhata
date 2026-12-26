import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/security/biometric_auth.dart';
import '../../core/settings/app_settings.dart';
import '../../data/backup.dart';

/// সেটিংস — থিম, অঙ্কের ধরন, PIN ও ফিঙ্গারপ্রিন্ট লক, ব্যাকআপ/CSV।
/// ব্যাকআপ ফাইল শেয়ার/সেভ/বাছাই চালু; লেখা কপি/পেস্টের বিকল্পও আছে।
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key});

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  final _settings = AppSettings.instance;

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onChanged);
  }

  @override
  void dispose() {
    _settings.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  void _snack(String text) {
    if (mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(text)));
    }
  }

  Future<void> _setPin() async {
    final pinCtrl = TextEditingController();
    final againCtrl = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('PIN বসান'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: pinCtrl,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(labelText: '৪–৬ অঙ্কের PIN'),
            ),
            TextField(
              controller: againCtrl,
              obscureText: true,
              keyboardType: TextInputType.number,
              maxLength: 6,
              decoration: const InputDecoration(labelText: 'আবার PIN লিখুন'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('বাতিল'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('সংরক্ষণ করুন'),
          ),
        ],
      ),
    );
    if (saved != true) return;
    final pin = pinCtrl.text.trim();
    if (pin.length < 4 || pin != againCtrl.text.trim()) {
      _snack('PIN মেলেনি বা ৪ অঙ্কের কম হয়েছে');
      return;
    }
    await _settings.setPin(pin);
    _snack('PIN লক চালু হয়েছে');
  }

  Future<void> _disablePin() async {
    final pinCtrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('PIN লক বন্ধ করুন'),
        content: TextField(
          controller: pinCtrl,
          obscureText: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(labelText: 'বর্তমান PIN'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('বাতিল'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('বন্ধ করুন'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    if (!await _settings.checkPin(pinCtrl.text.trim())) {
      _snack('PIN ভুল হয়েছে');
      return;
    }
    await _settings.disablePin();
    _snack('PIN লক বন্ধ হয়েছে');
  }

  Future<void> _toggleFingerprint(bool value) async {
    if (!value) {
      await _settings.setFingerprintEnabled(false);
      _snack('ফিঙ্গারপ্রিন্ট লক বন্ধ হয়েছে');
      return;
    }
    if (!_settings.pinEnabled) {
      _snack('আগে PIN লক চালু করুন, ফিঙ্গারপ্রিন্ট ব্যর্থ হলে PIN লাগবে');
      return;
    }
    if (!await BiometricAuth.isAvailable()) {
      _snack('এই ফোনে ফিঙ্গারপ্রিন্ট বসানো নেই');
      return;
    }
    if (!await BiometricAuth.authenticate()) {
      _snack('ফিঙ্গারপ্রিন্ট মেলেনি, আবার চেষ্টা করুন');
      return;
    }
    await _settings.setFingerprintEnabled(true);
    _snack('ফিঙ্গারপ্রিন্ট লক চালু হয়েছে');
  }

  Future<void> _backupFileAction(Future<void> Function() action) async {
    try {
      await action();
    } on FormatException catch (e) {
      _snack(e.message);
    } catch (_) {
      _snack('ফাইলের কাজটি করা যায়নি, আবার চেষ্টা করুন');
    }
  }

  Future<void> _showText(String title, Future<String> Function() load) async {
    final text = await load();
    if (!mounted) return;
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: double.maxFinite,
          child: SingleChildScrollView(child: SelectableText(text)),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('বন্ধ করুন'),
          ),
          FilledButton(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: text));
              if (dialogContext.mounted) Navigator.pop(dialogContext);
              _snack('কপি হয়েছে। নিরাপদ জায়গায় রেখে দিন।');
            },
            child: const Text('কপি করুন'),
          ),
        ],
      ),
    );
  }

  Future<void> _importBackup() async {
    final ctrl = TextEditingController();
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('ব্যাকআপ ফেরত আনুন'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
                'সতর্কতা: এখনকার সব তথ্য মুছে ব্যাকআপের তথ্য বসবে। ব্যাকআপের লেখা নিচে পেস্ট করুন।'),
            const SizedBox(height: 12),
            TextField(
              controller: ctrl,
              maxLines: 6,
              decoration: const InputDecoration(labelText: 'ব্যাকআপের লেখা'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('বাতিল'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('ফেরত আনুন'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await BackupService.importJson(ctrl.text);
      await _settings.load();
      _snack('ব্যাকআপ ফেরত এসেছে');
    } on FormatException catch (e) {
      _snack(e.message);
    } catch (_) {
      _snack('ব্যাকআপ পড়তে সমস্যা হয়েছে');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('সেটিংস')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.brightness_6),
                  title: const Text('থিম'),
                  subtitle: const Text('হালকা / ডার্ক / সিস্টেম অনুযায়ী'),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                  child: SegmentedButton<ThemeMode>(
                    segments: const [
                      ButtonSegment(
                          value: ThemeMode.light, label: Text('হালকা')),
                      ButtonSegment(
                          value: ThemeMode.dark, label: Text('ডার্ক')),
                      ButtonSegment(
                          value: ThemeMode.system, label: Text('সিস্টেম')),
                    ],
                    selected: {_settings.themeMode},
                    onSelectionChanged: (s) =>
                        _settings.setThemeMode(s.first),
                  ),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.pin),
                  title: const Text('বাংলা অঙ্ক'),
                  subtitle: const Text('বন্ধ করলে ইংরেজি অঙ্ক দেখাবে'),
                  value: _settings.banglaDigits,
                  onChanged: _settings.setBanglaDigits,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                SwitchListTile(
                  secondary: const Icon(Icons.lock),
                  title: const Text('PIN লক'),
                  subtitle: Text(_settings.pinEnabled
                      ? 'অ্যাপ খুললে PIN লাগবে'
                      : 'অ্যাপ খুলতে PIN বসান'),
                  value: _settings.pinEnabled,
                  onChanged: (v) => v ? _setPin() : _disablePin(),
                ),
                SwitchListTile(
                  secondary: const Icon(Icons.fingerprint),
                  title: const Text('ফিঙ্গারপ্রিন্ট লক'),
                  subtitle: Text(_settings.pinEnabled
                      ? 'PIN-এর বদলে ফিঙ্গারপ্রিন্টে খুলবে'
                      : 'আগে PIN লক চালু করতে হবে'),
                  value: _settings.fingerprintEnabled,
                  onChanged: _toggleFingerprint,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Card(
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.share),
                  title: const Text('ব্যাকআপ ফাইল শেয়ার করুন'),
                  subtitle: const Text('JSON ফাইল WhatsApp/Drive-এ পাঠান'),
                  onTap: () =>
                      _backupFileAction(BackupService.shareBackupFile),
                ),
                ListTile(
                  leading: const Icon(Icons.save_alt),
                  title: const Text('ব্যাকআপ ফাইল সেভ করুন'),
                  subtitle: const Text('ফোনের পছন্দের জায়গায় JSON ফাইল রাখুন'),
                  onTap: () => _backupFileAction(() async {
                    final saved = await BackupService.saveBackupFile();
                    _snack(saved ? 'ব্যাকআপ ফাইল সেভ হয়েছে' : 'সেভ বাতিল হয়েছে');
                  }),
                ),
                ListTile(
                  leading: const Icon(Icons.file_open),
                  title: const Text('ফাইল থেকে ব্যাকআপ ফেরত আনুন'),
                  subtitle:
                      const Text('সতর্কতা: এখনকার তথ্য মুছে ব্যাকআপ বসবে'),
                  onTap: () => _backupFileAction(() async {
                    final imported =
                        await BackupService.importBackupFromFile();
                    if (imported) {
                      await _settings.load();
                      _snack('ব্যাকআপ ফেরত এসেছে');
                    }
                  }),
                ),
                ListTile(
                  leading: const Icon(Icons.backup),
                  title: const Text('ব্যাকআপ নিন (লেখা কপি)'),
                  subtitle: const Text('সব তথ্যের কপি লেখা আকারে'),
                  onTap: () => _showText('ব্যাকআপ', BackupService.exportJson),
                ),
                ListTile(
                  leading: const Icon(Icons.restore),
                  title: const Text('ব্যাকআপ ফেরত আনুন'),
                  subtitle: const Text('আগের ব্যাকআপের লেখা পেস্ট করুন'),
                  onTap: _importBackup,
                ),
                ListTile(
                  leading: const Icon(Icons.table_chart),
                  title: const Text('হিসাবের CSV ফাইল শেয়ার করুন'),
                  subtitle: const Text('Excel-এ খোলার মতো তালিকা'),
                  onTap: () => _backupFileAction(BackupService.shareCsvFile),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          const Card(
            child: ListTile(
              leading: Icon(Icons.info_outline),
              title: Text('পকেটখাতা'),
              subtitle: Text('বাংলা আয়-খরচ, বাকি ও বাজার হিসাব। তথ্য ফোনেই থাকে।'),
            ),
          ),
        ],
      ),
    );
  }
}

/// PIN লক স্ক্রিন — লক চালু থাকলে অ্যাপ শুরুর আগে দেখায়।
class LockScreen extends StatefulWidget {
  const LockScreen({super.key, required this.onUnlocked});
  final VoidCallback onUnlocked;

  @override
  State<LockScreen> createState() => _LockScreenState();
}

class _LockScreenState extends State<LockScreen> {
  final _ctrl = TextEditingController();
  String? _error;

  @override
  void initState() {
    super.initState();
    if (AppSettings.instance.fingerprintEnabled) {
      WidgetsBinding.instance
          .addPostFrameCallback((_) => _tryFingerprint());
    }
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  Future<void> _tryFingerprint() async {
    if (await BiometricAuth.authenticate() && mounted) {
      widget.onUnlocked();
    }
  }

  Future<void> _tryUnlock() async {
    if (await AppSettings.instance.checkPin(_ctrl.text.trim())) {
      if (mounted) widget.onUnlocked();
    } else if (mounted) {
      setState(() => _error = 'PIN ভুল হয়েছে, আবার চেষ্টা করুন');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.lock, size: 48),
              const SizedBox(height: 16),
              const Text('পকেটখাতা',
                  style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold)),
              const SizedBox(height: 8),
              const Text('খুলতে PIN দিন'),
              const SizedBox(height: 24),
              TextField(
                controller: _ctrl,
                obscureText: true,
                keyboardType: TextInputType.number,
                maxLength: 6,
                textAlign: TextAlign.center,
                decoration: InputDecoration(
                  labelText: 'PIN',
                  errorText: _error,
                ),
                onSubmitted: (_) => _tryUnlock(),
              ),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: _tryUnlock,
                child: const Text('খুলুন'),
              ),
              if (AppSettings.instance.fingerprintEnabled) ...[
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _tryFingerprint,
                  icon: const Icon(Icons.fingerprint),
                  label: const Text('ফিঙ্গারপ্রিন্টে খুলুন'),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}
