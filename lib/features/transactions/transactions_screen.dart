import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/bangla_number.dart';
import '../../data/database.dart';
import '../../data/models.dart';

/// হিসাব তালিকা — মাস অনুযায়ী আয়-খরচ, মুছে ফেলার সুবিধাসহ।
class TransactionsScreen extends StatefulWidget {
  const TransactionsScreen({super.key});

  @override
  State<TransactionsScreen> createState() => _TransactionsScreenState();
}

class _TransactionsScreenState extends State<TransactionsScreen> {
  DateTime _month = DateTime.now();
  late Future<(List<Transaction>, Map<int, String>)> _future = _load();

  Future<(List<Transaction>, Map<int, String>)> _load() async {
    final db = AppDatabase.instance;
    return (await db.transactionsInMonth(_month), await db.categoryNames());
  }

  void _refresh() => setState(() => _future = _load());

  void _changeMonth(int delta) {
    setState(() {
      _month = DateTime(_month.year, _month.month + delta);
      _future = _load();
    });
  }

  Future<void> _confirmDelete(Transaction tx, String title) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('হিসাব মুছবেন?'),
        content: Text('$title · ${formatTaka(tx.amountPoisha)} মুছে ফেলা হবে।'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('না'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('হ্যাঁ, মুছুন'),
          ),
        ],
      ),
    );
    if (ok == true && tx.id != null) {
      await AppDatabase.instance.deleteTransaction(tx.id!);
      if (mounted) _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    const monthNames = [
      'জানুয়ারি', 'ফেব্রুয়ারি', 'মার্চ', 'এপ্রিল', 'মে', 'জুন',
      'জুলাই', 'আগস্ট', 'সেপ্টেম্বর', 'অক্টোবর', 'নভেম্বর', 'ডিসেম্বর',
    ];
    return Scaffold(
      appBar: AppBar(
        title: const Text('হিসাব'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'হালনাগাদ করুন',
            onPressed: _refresh,
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                IconButton(
                  icon: const Icon(Icons.chevron_left),
                  tooltip: 'আগের মাস',
                  onPressed: () => _changeMonth(-1),
                ),
                Text(
                  '${monthNames[_month.month - 1]} ${toBanglaDigits('${_month.year}')}',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                IconButton(
                  icon: const Icon(Icons.chevron_right),
                  tooltip: 'পরের মাস',
                  onPressed: () => _changeMonth(1),
                ),
              ],
            ),
          ),
          Expanded(
            child: FutureBuilder<(List<Transaction>, Map<int, String>)>(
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
                final (txs, names) = snapshot.data!;
                if (txs.isEmpty) {
                  return const Center(
                    child: Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'এই মাসে কোনো হিসাব নেই।\nনিচের ＋ বোতামে আয় বা খরচ যোগ করুন।',
                        textAlign: TextAlign.center,
                      ),
                    ),
                  );
                }
                final income = txs
                    .where((t) => t.type == TxType.income)
                    .fold(0, (s, t) => s + t.amountPoisha);
                final expense = txs
                    .where((t) => t.type == TxType.expense)
                    .fold(0, (s, t) => s + t.amountPoisha);
                return ListView(
                  padding: const EdgeInsets.all(16),
                  children: [
                    Card(
                      color: AppColors.primaryContainer,
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('আয় ${formatTaka(income)}'),
                            Text('খরচ ${formatTaka(expense)}'),
                            Text('বাকি ${formatTaka(income - expense)}',
                                style:
                                    const TextStyle(fontWeight: FontWeight.bold)),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 12),
                    for (final tx in txs)
                      Builder(builder: (context) {
                        final isIncome = tx.type == TxType.income;
                        final title = tx.note.isNotEmpty
                            ? tx.note
                            : (names[tx.categoryId] ?? 'হিসাব');
                        return Card(
                          child: ListTile(
                            leading: CircleAvatar(
                              backgroundColor: AppColors.primaryContainer,
                              child: Icon(
                                isIncome
                                    ? Icons.arrow_downward
                                    : Icons.arrow_upward,
                                color: AppColors.primary,
                              ),
                            ),
                            title: Text(title),
                            subtitle: Text(
                                '${names[tx.categoryId] ?? ''} · ${toBanglaDigits('${tx.date.day}/${tx.date.month}/${tx.date.year}')}'),
                            trailing: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  formatTaka(
                                    isIncome
                                        ? tx.amountPoisha
                                        : -tx.amountPoisha,
                                    sign: isIncome,
                                  ),
                                  style: TextStyle(
                                    fontWeight: FontWeight.bold,
                                    color: isIncome
                                        ? AppColors.income
                                        : AppColors.expense,
                                  ),
                                ),
                                IconButton(
                                  icon: const Icon(Icons.delete_outline),
                                  tooltip: 'মুছুন',
                                  onPressed: () => _confirmDelete(tx, title),
                                ),
                              ],
                            ),
                          ),
                        );
                      }),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
