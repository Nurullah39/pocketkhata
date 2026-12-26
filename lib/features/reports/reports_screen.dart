import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/bangla_number.dart';
import '../../data/backup.dart';
import '../../data/database.dart';
import '../../data/models.dart';

/// রিপোর্ট — ডেটাবেস থেকে এই মাসে ক্যাটাগরি অনুযায়ী খরচের বার ও সারসংক্ষেপ।
class ReportsScreen extends StatefulWidget {
  const ReportsScreen({super.key});

  @override
  State<ReportsScreen> createState() => _ReportsScreenState();
}

class _ReportData {
  const _ReportData({
    required this.rows,
    required this.incomePoisha,
    required this.expensePoisha,
  });
  final List<CategoryExpense> rows;
  final int incomePoisha;
  final int expensePoisha;
}

class _ReportsScreenState extends State<ReportsScreen> {
  late Future<_ReportData> _future = _load();

  Future<_ReportData> _load() async {
    final db = AppDatabase.instance;
    final now = DateTime.now();
    return _ReportData(
      rows: await db.expenseByCategory(now),
      incomePoisha: await db.totalInMonth(TxType.income, now),
      expensePoisha: await db.totalInMonth(TxType.expense, now),
    );
  }

  void _refresh() => setState(() => _future = _load());

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('রিপোর্ট'),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            tooltip: 'হালনাগাদ করুন',
            onPressed: _refresh,
          ),
        ],
      ),
      body: FutureBuilder<_ReportData>(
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
          final maxPoisha = data.rows.isEmpty
              ? 0
              : data.rows.map((r) => r.totalPoisha).reduce(
                  (a, b) => a > b ? a : b);
          return RefreshIndicator(
            onRefresh: () async => _refresh(),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  color: AppColors.primaryContainer,
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('আয় ${formatTaka(data.incomePoisha)}'),
                        Text('খরচ ${formatTaka(data.expensePoisha)}'),
                        Text(
                            'বাকি ${formatTaka(data.incomePoisha - data.expensePoisha)}',
                            style:
                                const TextStyle(fontWeight: FontWeight.bold)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                Text('এই মাসে ক্যাটাগরি অনুযায়ী খরচ',
                    style: Theme.of(context).textTheme.titleMedium),
                const SizedBox(height: 16),
                if (data.rows.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                          'এই মাসে এখনো খরচের হিসাব নেই। খরচ যোগ করলে এখানে ক্যাটাগরি অনুযায়ী দেখা যাবে।'),
                    ),
                  )
                else
                  for (final row in data.rows) ...[
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(row.categoryName),
                        Text(formatTaka(row.totalPoisha)),
                      ],
                    ),
                    const SizedBox(height: 6),
                    LinearProgressIndicator(
                      value: maxPoisha == 0
                          ? 0
                          : row.totalPoisha / maxPoisha,
                      minHeight: 12,
                      borderRadius: BorderRadius.circular(8),
                      color: AppColors.primary,
                      backgroundColor: AppColors.primaryContainer,
                    ),
                    const SizedBox(height: 16),
                  ],
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: () async {
                    try {
                      await BackupService.shareCsvFile();
                    } catch (_) {
                      if (context.mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('CSV শেয়ার করা যায়নি')),
                        );
                      }
                    }
                  },
                  icon: const Icon(Icons.download),
                  label: const Text('CSV ফাইল শেয়ার করুন'),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
