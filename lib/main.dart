import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/notifications/bill_notifications.dart';
import 'core/settings/app_settings.dart';
import 'core/theme/app_theme.dart';
import 'data/models.dart';
import 'features/baki/baki_screen.dart';
import 'features/bazar/bazar_screen.dart';
import 'features/home/home_screen.dart';
import 'features/reports/reports_screen.dart';
import 'features/settings/settings_screen.dart';
import 'features/transactions/add_transaction_screen.dart';
import 'features/transactions/transactions_screen.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await AppSettings.instance.load();
  await BillNotifications.initialize();
  // মাসিক বিলের পরের রিমাইন্ডারসহ সব রিমাইন্ডার নতুন করে সাজানো হয়।
  await BillNotifications.syncAll();
  runApp(const ProviderScope(child: PocketKhataApp()));
}

class PocketKhataApp extends StatefulWidget {
  const PocketKhataApp({super.key});

  @override
  State<PocketKhataApp> createState() => _PocketKhataAppState();
}

class _PocketKhataAppState extends State<PocketKhataApp> {
  final _settings = AppSettings.instance;
  bool _unlocked = false;

  @override
  void initState() {
    super.initState();
    _settings.addListener(_onSettingsChanged);
  }

  @override
  void dispose() {
    _settings.removeListener(_onSettingsChanged);
    super.dispose();
  }

  void _onSettingsChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final locked = _settings.lockEnabled && !_unlocked;
    return MaterialApp(
      title: 'পকেটখাতা',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: _settings.themeMode,
      home: locked
          ? LockScreen(onUnlocked: () => setState(() => _unlocked = true))
          : const MainShell(),
    );
  }
}

/// নিচের নেভিগেশন: হোম | হিসাব | বাকি | বাজার | রিপোর্ট + ভাসমান ＋ বোতাম।
class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _index = 0;

  // নতুন হিসাব যোগ হলে স্ক্রিনগুলো ডেটাবেস থেকে আবার পড়তে বাধ্য করা হয়।
  int _refreshTick = 0;

  List<Widget> get _pages => [
        HomeScreen(key: ValueKey('home-$_refreshTick')),
        TransactionsScreen(key: ValueKey('tx-$_refreshTick')),
        BakiScreen(key: ValueKey('baki-$_refreshTick')),
        BazarScreen(key: ValueKey('bazar-$_refreshTick')),
        ReportsScreen(key: ValueKey('reports-$_refreshTick')),
      ];

  Future<void> _openAdd(TxType type) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (_) => AddTransactionScreen(initialType: type),
      ),
    );
    if (saved == true && mounted) {
      setState(() => _refreshTick++);
    }
  }

  void _openAddMenu() {
    showModalBottomSheet<void>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.arrow_upward),
              title: const Text('খরচ যোগ করুন'),
              onTap: () {
                Navigator.pop(sheetContext);
                _openAdd(TxType.expense);
              },
            ),
            ListTile(
              leading: const Icon(Icons.arrow_downward),
              title: const Text('আয় যোগ করুন'),
              onTap: () {
                Navigator.pop(sheetContext);
                _openAdd(TxType.income);
              },
            ),
            ListTile(
              leading: const Icon(Icons.people),
              title: const Text('বাকি যোগ করুন'),
              onTap: () {
                Navigator.pop(sheetContext);
                setState(() => _index = 2);
              },
            ),
            ListTile(
              leading: const Icon(Icons.shopping_basket),
              title: const Text('বাজার পণ্য যোগ করুন'),
              onTap: () {
                Navigator.pop(sheetContext);
                setState(() => _index = 3);
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: _index, children: _pages),
      floatingActionButton: FloatingActionButton(
        onPressed: _openAddMenu,
        tooltip: 'যোগ করুন',
        child: const Icon(Icons.add),
      ),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _index,
        onDestinationSelected: (i) => setState(() => _index = i),
        destinations: const [
          NavigationDestination(icon: Icon(Icons.home), label: 'হোম'),
          NavigationDestination(icon: Icon(Icons.list_alt), label: 'হিসাব'),
          NavigationDestination(icon: Icon(Icons.people), label: 'বাকি'),
          NavigationDestination(
              icon: Icon(Icons.shopping_basket), label: 'বাজার'),
          NavigationDestination(icon: Icon(Icons.bar_chart), label: 'রিপোর্ট'),
        ],
      ),
    );
  }
}

