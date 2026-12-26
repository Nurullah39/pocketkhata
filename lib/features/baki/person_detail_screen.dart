import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/bangla_number.dart';
import '../../data/database.dart';
import '../../data/models.dart';

/// ব্যক্তির বিবরণ — তার বাকির তালিকা ও আংশিক শোধ যোগ।
class PersonDetailScreen extends StatefulWidget {
  const PersonDetailScreen({super.key, required this.person});
  final Person person;

  @override
  State<PersonDetailScreen> createState() => _PersonDetailScreenState();
}

class _PersonDetailScreenState extends State<PersonDetailScreen> {
  late Future<List<BakiEntry>> _future =
      AppDatabase.instance.bakiEntriesForPerson(widget.person.id!);

  void _refresh() => setState(() =>
      _future = AppDatabase.instance.bakiEntriesForPerson(widget.person.id!));

  Future<void> _addPayment(BakiEntry entry) async {
    final amountCtrl = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('আংশিক শোধ যোগ করুন'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('বাকি আছে ${formatTaka(entry.remainingPoisha)}'),
            const SizedBox(height: 12),
            TextField(
              controller: amountCtrl,
              autofocus: true,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                  prefixText: '৳ ', labelText: 'শোধের পরিমাণ', hintText: '০'),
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
    final poisha = parseTakaToPoisha(amountCtrl.text);
    if (poisha == null || poisha <= 0) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('সঠিক টাকার অঙ্ক লিখুন')),
        );
      }
      return;
    }
    final applied =
        await AppDatabase.instance.addBakiPayment(entry.id!, poisha);
    if (mounted) {
      _refresh();
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('শোধ ধরা হয়েছে ${formatTaka(applied)}')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(widget.person.name)),
      body: FutureBuilder<List<BakiEntry>>(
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
          final entries = snapshot.data!;
          if (entries.isEmpty) {
            return const Center(child: Text('এই ব্যক্তির কোনো বাকি নেই।'));
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              for (final entry in entries)
                Card(
                  child: ListTile(
                    leading: CircleAvatar(
                      backgroundColor: AppColors.primaryContainer,
                      child: Icon(
                        entry.direction == BakiDirection.receivable
                            ? Icons.arrow_downward
                            : Icons.arrow_upward,
                        color: AppColors.primary,
                      ),
                    ),
                    title: Text(
                      entry.direction == BakiDirection.receivable
                          ? 'আমি পাব ${formatTaka(entry.remainingPoisha)}'
                          : 'আমি দেব ${formatTaka(entry.remainingPoisha)}',
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: entry.isSettled
                            ? null
                            : entry.direction == BakiDirection.receivable
                                ? AppColors.income
                                : AppColors.expense,
                      ),
                    ),
                    subtitle: Text(
                      entry.isSettled
                          ? 'মিটে গেছে · মোট ছিল ${formatTaka(entry.amountPoisha)}'
                          : 'মোট ${formatTaka(entry.amountPoisha)} · শোধ হয়েছে ${formatTaka(entry.paidPoisha)} · ${toBanglaDigits('${entry.date.day}/${entry.date.month}/${entry.date.year}')}',
                    ),
                    trailing: entry.isSettled
                        ? const Icon(Icons.check_circle,
                            color: AppColors.income)
                        : FilledButton.tonal(
                            onPressed: () => _addPayment(entry),
                            child: const Text('শোধ যোগ'),
                          ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
