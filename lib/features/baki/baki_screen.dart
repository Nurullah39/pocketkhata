import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/bangla_number.dart';
import '../../data/database.dart';
import '../../data/models.dart';
import 'person_detail_screen.dart';

/// বাকি খাতা — ডেটাবেস থেকে ব্যক্তি অনুযায়ী পাব/দেব, নতুন বাকি যোগসহ।
class BakiScreen extends StatefulWidget {
  const BakiScreen({super.key});

  @override
  State<BakiScreen> createState() => _BakiScreenState();
}

class _BakiScreenState extends State<BakiScreen> {
  late Future<List<PersonBalance>> _future =
      AppDatabase.instance.peopleWithBalance();

  void _refresh() =>
      setState(() => _future = AppDatabase.instance.peopleWithBalance());

  Future<void> _addBaki() async {
    final nameCtrl = TextEditingController();
    final amountCtrl = TextEditingController();
    var direction = BakiDirection.receivable;
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('বাকি যোগ করুন'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameCtrl,
                autofocus: true,
                decoration: const InputDecoration(labelText: 'ব্যক্তি বা দোকানের নাম'),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: amountCtrl,
                keyboardType:
                    const TextInputType.numberWithOptions(decimal: true),
                decoration: const InputDecoration(
                  prefixText: '৳ ',
                  labelText: 'পরিমাণ',
                  hintText: '০',
                ),
              ),
              const SizedBox(height: 12),
              SegmentedButton<BakiDirection>(
                segments: const [
                  ButtonSegment(
                      value: BakiDirection.receivable, label: Text('আমি পাব')),
                  ButtonSegment(
                      value: BakiDirection.payable, label: Text('আমি দেব')),
                ],
                selected: {direction},
                onSelectionChanged: (s) =>
                    setDialogState(() => direction = s.first),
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
    final db = AppDatabase.instance;
    final personId = await db.personIdByName(name);
    await db.insertBaki(BakiEntry(
      personId: personId,
      direction: direction,
      amountPoisha: poisha,
      date: DateTime.now(),
    ));
    if (mounted) _refresh();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('বাকি খাতা'),
        actions: [
          IconButton(
            icon: const Icon(Icons.person_add_alt),
            tooltip: 'বাকি যোগ করুন',
            onPressed: _addBaki,
          ),
        ],
      ),
      body: FutureBuilder<List<PersonBalance>>(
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
          final people = snapshot.data!;
          final receivable =
              people.fold(0, (s, p) => s + p.receivablePoisha);
          final payable = people.fold(0, (s, p) => s + p.payablePoisha);
          return RefreshIndicator(
            onRefresh: () async => _refresh(),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _TotalCard(
                          label: 'মোট পাব',
                          poisha: receivable,
                          color: AppColors.income),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _TotalCard(
                          label: 'মোট দেব',
                          poisha: payable,
                          color: AppColors.expense),
                    ),
                  ],
                ),
                const SizedBox(height: 16),
                if (people.isEmpty)
                  const Card(
                    child: Padding(
                      padding: EdgeInsets.all(16),
                      child: Text(
                          'এখনো বাকির হিসাব নেই। ওপরের যোগ বোতামে প্রথম বাকি যোগ করুন।'),
                    ),
                  )
                else
                  for (final p in people)
                    _PersonRow(balance: p, onReturn: _refresh),
              ],
            ),
          );
        },
      ),
    );
  }
}

class _TotalCard extends StatelessWidget {
  const _TotalCard(
      {required this.label, required this.poisha, required this.color});
  final String label;
  final int poisha;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label),
            Text(formatTaka(poisha),
                style: TextStyle(
                    fontSize: 20, fontWeight: FontWeight.bold, color: color)),
          ],
        ),
      ),
    );
  }
}

class _PersonRow extends StatelessWidget {
  const _PersonRow({required this.balance, required this.onReturn});
  final PersonBalance balance;
  final VoidCallback onReturn;

  @override
  Widget build(BuildContext context) {
    final net = balance.netPoisha;
    final receivable = net >= 0;
    final details = <String>[
      if (balance.receivablePoisha > 0)
        'পাব ${formatTaka(balance.receivablePoisha)}',
      if (balance.payablePoisha > 0)
        'দেব ${formatTaka(balance.payablePoisha)}',
    ];
    return Card(
      child: ListTile(
        onTap: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (_) => PersonDetailScreen(person: balance.person),
            ),
          );
          onReturn();
        },
        leading: CircleAvatar(
            child: Text(balance.person.name.characters.first)),
        title: Text(balance.person.name),
        subtitle: Text(details.isEmpty ? 'হিসাব মিটে গেছে' : details.join(' · ')),
        trailing: Text(
          formatTaka(net, sign: receivable && net != 0),
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: receivable ? AppColors.income : AppColors.expense,
          ),
        ),
      ),
    );
  }
}
