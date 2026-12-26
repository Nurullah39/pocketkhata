import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/bangla_number.dart';
import '../../data/database.dart';
import '../../data/models.dart';
import '../bills/bills_screen.dart';
import '../budget/budget_screen.dart';
import '../settings/settings_screen.dart';

/// হোম ড্যাশবোর্ড — আসল ডেটাবেস থেকে এই মাসের আয়, খরচ, বাজেট ও সাম্প্রতিক হিসাব।
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeData {
  const _HomeData({
    required this.incomePoisha,
    required this.expensePoisha,
    required this.budgetPoisha,
    required this.recent,
    required this.categoryNames,
  });
  final int incomePoisha;
  final int expensePoisha;
  final int? budgetPoisha; // মোট বাজেট বসানো না থাকলে null
  final List<Transaction> recent;
  final Map<int, String> categoryNames;
}

class _HomeScreenState extends State<HomeScreen> {
  late Future<_HomeData> _future = _load();

  Future<_HomeData> _load() async {
    final db = AppDatabase.instance;
    final now = DateTime.now();
    final budgets = await db.budgetsInMonth(now);
    int? totalBudget;
    for (final b in budgets) {
      if (b.categoryId == null) totalBudget = b.limitPoisha;
    }
    return _HomeData(
      incomePoisha: await db.totalInMonth(TxType.income, now),
      expensePoisha: await db.totalInMonth(TxType.expense, now),
      budgetPoisha: totalBudget,
      recent: await db.recentTransactions(limit: 5),
      categoryNames: await db.categoryNames(),
    );
  }

  void _refresh() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('পকেটখাতা'),
        actions: [
          IconButton(
            icon: const Icon(Icons.receipt_long),
            tooltip: 'বিল রিমাইন্ডার',
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const BillsScreen()),
              );
              _refresh();
            },
          ),
          IconButton(
            icon: const Icon(Icons.settings),
            tooltip: 'সেটিংস',
            onPressed: () async {
              await Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const SettingsScreen()),
              );
              _refresh();
            },
          ),
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'হালনাগাদ করুন',
            onPressed: _refresh,
          ),
        ],
      ),
      body: FutureBuilder<_HomeData>(
        future: _future,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _ErrorView(onRetry: _refresh);
          }
          final data = snapshot.data!;
          final remaining = data.incomePoisha - data.expensePoisha;
          return RefreshIndicator(
            onRefresh: () async => _refresh(),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  color: AppColors.primary,
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('এই মাসে বাকি আছে',
                            style: TextStyle(color: Colors.white70)),
                        Text(formatTaka(remaining),
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 32,
                                fontWeight: FontWeight.bold)),
                        const SizedBox(height: 12),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text('আয় ${formatTaka(data.incomePoisha)}',
                                style: const TextStyle(color: Colors.white)),
                            Text('খরচ ${formatTaka(data.expensePoisha)}',
                                style: const TextStyle(color: Colors.white)),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                _BudgetCard(data: data, onReturn: _refresh),
                const SizedBox(height: 16),
                Text('সাম্প্রতিক হিসাব',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 8),
                if (data.recent.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                          'এখনো কোনো হিসাব নেই। নিচের ＋ বোতামে চাপ দিয়ে প্রথম আয় বা খরচ যোগ করুন।'),
                    ),
                  )
                else
                  for (final tx in data.recent)
                    _TxRow(
                      title: tx.note.isNotEmpty
                          ? tx.note
                          : (data.categoryNames[tx.categoryId] ?? 'হিসাব'),
                      subtitle:
                          '${data.categoryNames[tx.categoryId] ?? ''} · ${toBanglaDigits('${tx.date.day}/${tx.date.month}/${tx.date.year}')}',
                      amountPoisha: tx.type == TxType.income
                          ? tx.amountPoisha
                          : -tx.amountPoisha,
                    ),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _BudgetCard extends StatelessWidget {
  const _BudgetCard({required this.data, required this.onReturn});
  final _HomeData data;
  final VoidCallback onReturn;

  @override
  Widget build(BuildContext context) {
    final budget = data.budgetPoisha;
    return Card(
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const BudgetScreen()),
          );
          onReturn();
        },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    budget == null
                        ? 'মাসিক বাজেট বসানো হয়নি'
                        : 'মাসিক বাজেট ${formatTaka(budget)}',
                    style: Theme.of(context).textTheme.titleMedium,
                  ),
                  const Icon(Icons.chevron_right),
                ],
              ),
              const SizedBox(height: 8),
              if (budget == null || budget <= 0)
                const Text('বাজেট বসাতে এখানে চাপ দিন।')
              else ...[
                Builder(builder: (context) {
                  final used = data.expensePoisha / budget;
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      LinearProgressIndicator(
                        value: used.clamp(0, 1),
                        minHeight: 10,
                        borderRadius: BorderRadius.circular(8),
                        color: used > 1
                            ? AppColors.expense
                            : used > 0.8
                                ? AppColors.warning
                                : AppColors.primary,
                      ),
                      const SizedBox(height: 8),
                      Text(
                          'খরচ হয়েছে ${toBanglaDigits('${(used * 100).round()}%')} · বাকি ${formatTaka(budget - data.expensePoisha)}'),
                    ],
                  );
                }),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _TxRow extends StatelessWidget {
  const _TxRow(
      {required this.title, required this.subtitle, required this.amountPoisha});
  final String title;
  final String subtitle;
  final int amountPoisha;

  @override
  Widget build(BuildContext context) {
    final income = amountPoisha >= 0;
    return Card(
      child: ListTile(
        leading: CircleAvatar(
          backgroundColor: AppColors.primaryContainer,
          child: Icon(income ? Icons.arrow_downward : Icons.arrow_upward,
              color: AppColors.primary),
        ),
        title: Text(title),
        subtitle: Text(subtitle),
        trailing: Text(
          formatTaka(amountPoisha, sign: income),
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: income ? AppColors.income : AppColors.expense,
          ),
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.onRetry});
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Text('তথ্য পড়তে সমস্যা হয়েছে।'),
          const SizedBox(height: 12),
          FilledButton(onPressed: onRetry, child: const Text('আবার চেষ্টা করুন')),
        ],
      ),
    );
  }
}
