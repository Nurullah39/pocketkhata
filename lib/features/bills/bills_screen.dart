import 'package:flutter/material.dart';

import '../../core/notifications/bill_notifications.dart';
import '../../core/theme/app_theme.dart';
import '../../core/utils/bangla_number.dart';
import '../../data/database.dart';
import '../../data/models.dart';

/// বিল রিমাইন্ডার — বিল যোগ, তালিকা, পরিশোধ চিহ্নিত।
/// শেষ তারিখের আগের দিন সকাল ৯টায় নোটিফিকেশন যাবে
/// (core/notifications/bill_notifications.dart)।
class BillsScreen extends StatefulWidget {
  const BillsScreen({super.key});

  @override
  State<BillsScreen> createState() => _BillsScreenState();
}

class _BillsScreenState extends State<BillsScreen> {
  late Future<List<Bill>> _future = AppDatabase.instance.bills();

  void _refresh() =>
      setState(() => _future = AppDatabase.instance.bills());

  Future<void> _addBill() async {
    final nameCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    var dueDate = DateTime.now().add(const Duration(days: 7));
    var repeats = true;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('বিল যোগ করুন'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  autofocus: true,
                  decoration: const InputDecoration(
                      labelText: 'বিলের নাম (যেমন বিদ্যুৎ বিল)'),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: amountCtrl,
                  keyboardType:
                      const TextInputType.numberWithOptions(decimal: true),
                  decoration: const InputDecoration(
                      prefixText: '৳ ', labelText: 'পরিমাণ', hintText: '০'),
                ),
                const SizedBox(height: 12),
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('শেষ তারিখ'),
                  subtitle: Text(toBanglaDigits(
                      '${dueDate.day}/${dueDate.month}/${dueDate.year}')),
                  trailing: const Icon(Icons.calendar_month),
                  onTap: () async {
                    final picked = await showDatePicker(
                      context: context,
                      initialDate: dueDate,
                      firstDate: DateTime.now()
                          .subtract(const Duration(days: 365)),
                      lastDate:
                          DateTime.now().add(const Duration(days: 365 * 2)),
                    );
                    if (picked != null) {
                      setDialogState(() => dueDate = picked);
                    }
                  },
                ),
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('প্রতি মাসে একই তারিখে'),
                  value: repeats,
                  onChanged: (v) => setDialogState(() => repeats = v),
                ),
              ],
            ),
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
      ),
    );
    if (saved != true) return;
    final name = nameCtrl.text.trim();
    final poisha = parseTakaToPoisha(amountCtrl.text);
    if (name.isEmpty || poisha == null || poisha <= 0) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('নাম ও সঠিক টাকার অঙ্ক লিখুন')),
        );
      }
      return;
    }
    final bill = Bill(
      name: name,
      amountPoisha: poisha,
      dueDate: dueDate,
      repeatsMonthly: repeats,
    );
    final id = await AppDatabase.instance.insertBill(bill);
    // Android 13+-এ নোটিফিকেশনের অনুমতি বিল যোগের সময়ই চাওয়া হয়।
    await BillNotifications.requestPermission();
    await BillNotifications.scheduleFor(
        Bill(id: id, name: name, amountPoisha: poisha, dueDate: dueDate,
            repeatsMonthly: repeats));
    if (mounted) _refresh();
  }

  Future<void> _markPaid(Bill bill) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('বিল পরিশোধ হয়েছে?'),
        content: Text(
            '${bill.name} · ${formatTaka(bill.amountPoisha)} খরচ হিসেবে যোগ হবে'
            '${bill.repeatsMonthly ? ' এবং পরের মাসের তারিখ বসবে' : ''}।'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('বাতিল'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('পরিশোধ হয়েছে'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await AppDatabase.instance.markBillPaid(bill);
    // মাসিক বিল হলে পরের মাসের রিমাইন্ডার তৈরি করা হয়।
    await BillNotifications.syncAll();
    if (mounted) {
      _refresh();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('বিল পরিশোধ ধরা হয়েছে')),
      );
    }
  }

  Future<void> _delete(Bill bill) async {
    if (bill.id == null) return;
    await AppDatabase.instance.deleteBill(bill.id!);
    await BillNotifications.cancelFor(bill.id!);
    if (mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('বিল রিমাইন্ডার'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_alarm),
            tooltip: 'বিল যোগ করুন',
            onPressed: _addBill,
          ),
        ],
      ),
      body: FutureBuilder<List<Bill>>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return Center(
              child: FilledButton(
                onPressed: _refresh,
                child: const Text('আবার চেষ্টা করুন'),
              ),
            );
          }
          final bills = snapshot.data!;
          if (bills.isEmpty) {
            return const Center(
              child: Padding(
                padding: EdgeInsets.all(24),
                child: Text(
                  'এখনো কোনো বিল নেই। ওপরের যোগ বোতামে বিদ্যুৎ, গ্যাস, ইন্টারনেটের মতো বিল যোগ করুন।',
                  textAlign: TextAlign.center,
                ),
              ),
            );
          }
          final now = DateTime.now();
          final today = DateTime(now.year, now.month, now.day);
          return RefreshIndicator(
            onRefresh: () async => _refresh(),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                for (final bill in bills)
                  Card(
                    child: ListTile(
                      leading: CircleAvatar(
                        backgroundColor: AppColors.primaryContainer,
                        child: const Icon(Icons.receipt_long,
                            color: AppColors.primary),
                      ),
                      title: Text(bill.name),
                      subtitle: Text(_dueText(bill, today)),
                      trailing: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(formatTaka(bill.amountPoisha),
                              style:
                                  const TextStyle(fontWeight: FontWeight.bold)),
                          IconButton(
                            icon: const Icon(Icons.check_circle_outline),
                            tooltip: 'পরিশোধ হয়েছে',
                            onPressed: () => _markPaid(bill),
                          ),
                          IconButton(
                            icon: const Icon(Icons.delete_outline),
                            tooltip: 'মুছুন',
                            onPressed: () => _delete(bill),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      ),
    );
  }

  String _dueText(Bill bill, DateTime today) {
    final due = DateTime(bill.dueDate.year, bill.dueDate.month, bill.dueDate.day);
    final days = due.difference(today).inDays;
    final dateText =
        toBanglaDigits('${due.day}/${due.month}/${due.year}');
    final repeat = bill.repeatsMonthly ? ' · প্রতি মাসে' : '';
    if (!bill.repeatsMonthly && bill.isPaidForCurrentDue) {
      return 'পরিশোধ হয়েছে · $dateText$repeat';
    }
    if (days < 0) return 'মেয়াদ পেরিয়েছে ${toBanglaDigits('${-days}')} দিন · $dateText$repeat';
    if (days == 0) return 'আজই শেষ তারিখ · $dateText$repeat';
    return 'বাকি ${toBanglaDigits('$days')} দিন · $dateText$repeat';
  }
}
