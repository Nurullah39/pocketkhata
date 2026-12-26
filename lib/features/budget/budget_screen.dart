import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/bangla_number.dart';
import '../../data/database.dart';
import '../../data/models.dart';

/// বাজেট স্ক্রিন — মোট বাজেট ও ক্যাটাগরি অনুযায়ী বাজেট, খরচের অগ্রগতিসহ।
class BudgetScreen extends StatefulWidget {
  const BudgetScreen({super.key});

  @override
  State<BudgetScreen> createState() => _BudgetScreenState();
}

class _BudgetData {
  const _BudgetData({
    required this.budgets,
    required this.expenseCategories,
    required this.spentByCategory,
    required this.totalSpentPoisha,
  });
  final List<Budget> budgets;
  final List<Category> expenseCategories;
  final Map<int?, int> spentByCategory;
  final int totalSpentPoisha;
}

class _BudgetScreenState extends State<BudgetScreen> {
  late Future<_BudgetData> _future = _load();

  Future<_BudgetData> _load() async {
    final db = AppDatabase.instance;
    final now = DateTime.now();
    final spentRows = await db.expenseByCategory(now);
    return _BudgetData(
      budgets: await db.budgetsInMonth(now),
      expenseCategories: await db.categories(TxType.expense),
      spentByCategory: {
        for (final r in spentRows) r.categoryId: r.totalPoisha
      },
      totalSpentPoisha: await db.totalInMonth(TxType.expense, now),
    );
  }

  void _refresh() => setState(() => _future = _load());

  Future<void> _editBudget({int? categoryId, required String title, int? currentPoisha}) async {
    final ctrl = TextEditingController(
      text: currentPoisha == null
          ? ''
          : toBanglaDigits('${currentPoisha ~/ 100}'),
    );
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: ctrl,
          keyboardType: const TextInputType.numberWithOptions(decimal: true),
          autofocus: true,
          decoration: const InputDecoration(
            prefixText: '৳ ',
            labelText: 'মাসিক বাজেট',
            hintText: '০',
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
    );
    if (saved != true) return;
    final poisha = parseTakaToPoisha(ctrl.text);
    if (poisha == null || poisha <= 0) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('সঠিক টাকার অঙ্ক লিখুন')),
        );
      }
      return;
    }
    await AppDatabase.instance
        .setBudget(DateTime.now(), poisha, categoryId: categoryId);
    if (mounted) _refresh();
  }

  Widget _budgetTile({
    required String title,
    required int spentPoisha,
    required int? limitPoisha,
    required VoidCallback onEdit,
  }) {
    return Card(
      child: ListTile(
        title: Text(title),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const SizedBox(height: 6),
            if (limitPoisha == null || limitPoisha <= 0)
              Text('বাজেট বসানো হয়নি · খরচ ${formatTaka(spentPoisha)}')
            else ...[
              LinearProgressIndicator(
                value: (spentPoisha / limitPoisha).clamp(0, 1),
                minHeight: 8,
                borderRadius: BorderRadius.circular(8),
                color: spentPoisha > limitPoisha
                    ? AppColors.expense
                    : spentPoisha > limitPoisha * 0.8
                        ? AppColors.warning
                        : AppColors.primary,
              ),
              const SizedBox(height: 6),
              Text(
                  'খরচ ${formatTaka(spentPoisha)} / বাজেট ${formatTaka(limitPoisha)} · বাকি ${formatTaka(limitPoisha - spentPoisha)}'),
            ],
          ],
        ),
        trailing: IconButton(
          icon: const Icon(Icons.edit_outlined),
          tooltip: 'বাজেট বসান',
          onPressed: onEdit,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('মাসিক বাজেট')),
      body: FutureBuilder<_BudgetData>(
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
          final data = snapshot.data!;
          int? totalLimit;
          final limitByCategory = <int, int>{};
          for (final b in data.budgets) {
            if (b.categoryId == null) {
              totalLimit = b.limitPoisha;
            } else {
              limitByCategory[b.categoryId!] = b.limitPoisha;
            }
          }
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              _budgetTile(
                title: 'মোট বাজেট',
                spentPoisha: data.totalSpentPoisha,
                limitPoisha: totalLimit,
                onEdit: () => _editBudget(
                    title: 'মোট মাসিক বাজেট', currentPoisha: totalLimit),
              ),
              const SizedBox(height: 16),
              Text('ক্যাটাগরি অনুযায়ী',
                  style: Theme.of(context).textTheme.titleMedium),
              const SizedBox(height: 8),
              for (final c in data.expenseCategories)
                _budgetTile(
                  title: c.name,
                  spentPoisha: data.spentByCategory[c.id] ?? 0,
                  limitPoisha: limitByCategory[c.id],
                  onEdit: () => _editBudget(
                    categoryId: c.id,
                    title: '${c.name} — মাসিক বাজেট',
                    currentPoisha: limitByCategory[c.id],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
