import 'package:flutter/material.dart';

import '../../core/utils/bangla_number.dart';
import '../../data/database.dart';
import '../../data/models.dart';

/// আয়/খরচ যোগ করার স্ক্রিন।
class AddTransactionScreen extends StatefulWidget {
  const AddTransactionScreen({super.key, this.initialType = TxType.expense});
  final TxType initialType;

  @override
  State<AddTransactionScreen> createState() => _AddTransactionScreenState();
}

class _AddTransactionScreenState extends State<AddTransactionScreen> {
  late TxType _type = widget.initialType;
  final _amountCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();
  int? _categoryId;
  List<Category> _categories = [];

  @override
  void initState() {
    super.initState();
    _loadCategories();
  }

  Future<void> _loadCategories() async {
    final cats = await AppDatabase.instance.categories(_type);
    if (!mounted) return;
    setState(() {
      _categories = cats;
      _categoryId = cats.isEmpty ? null : cats.first.id;
    });
  }

  Future<void> _save() async {
    final poisha = parseTakaToPoisha(_amountCtrl.text);
    if (poisha == null || poisha <= 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('সঠিক টাকার অঙ্ক লিখুন')),
      );
      return;
    }
    await AppDatabase.instance.insertTransaction(Transaction(
      type: _type,
      amountPoisha: poisha,
      categoryId: _categoryId,
      date: DateTime.now(),
      note: _noteCtrl.text.trim(),
    ));
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  void dispose() {
    _amountCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('হিসাব যোগ করুন')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<TxType>(
            segments: const [
              ButtonSegment(value: TxType.expense, label: Text('খরচ')),
              ButtonSegment(value: TxType.income, label: Text('আয়')),
            ],
            selected: {_type},
            onSelectionChanged: (s) {
              setState(() => _type = s.first);
              _loadCategories();
            },
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _amountCtrl,
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: const TextStyle(fontSize: 28, fontWeight: FontWeight.bold),
            decoration: const InputDecoration(
              prefixText: '৳ ',
              labelText: 'পরিমাণ',
              hintText: '০',
            ),
          ),
          const SizedBox(height: 16),
          const Text('ক্যাটাগরি'),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final c in _categories)
                ChoiceChip(
                  label: Text(c.name),
                  selected: _categoryId == c.id,
                  onSelected: (_) => setState(() => _categoryId = c.id),
                ),
            ],
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _noteCtrl,
            decoration: const InputDecoration(labelText: 'নোট (ঐচ্ছিক)'),
          ),
          const SizedBox(height: 24),
          FilledButton(onPressed: _save, child: const Text('সংরক্ষণ করুন')),
        ],
      ),
    );
  }
}
