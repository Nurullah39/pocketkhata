import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';
import '../../core/utils/bangla_number.dart';
import '../../data/database.dart';
import '../../data/models.dart';

/// বাজার তালিকা — ডেটাবেসে সংরক্ষিত; টিক, যোগ ও মুছে ফেলা স্থায়ী থাকে।
class BazarScreen extends StatefulWidget {
  const BazarScreen({super.key});

  @override
  State<BazarScreen> createState() => _BazarScreenState();
}

class _BazarScreenState extends State<BazarScreen> {
  BazarList? _list;
  List<BazarItem> _items = [];
  bool _loading = true;
  bool _hasError = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _hasError = false;
    });
    try {
      final db = AppDatabase.instance;
      final list = await db.activeBazarList();
      final items = await db.bazarItems(list.id!);
      if (!mounted) return;
      setState(() {
        _list = list;
        _items = items;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _hasError = true;
      });
    }
  }

  int get _total => _items.fold(0, (s, i) => s + i.effectivePoisha);
  int get _boughtTotal => _items
      .where((i) => i.isBought)
      .fold(0, (s, i) => s + i.effectivePoisha);

  Future<void> _toggle(BazarItem item, bool bought) async {
    setState(() {
      _items = [
        for (final i in _items)
          if (i.id == item.id) i.copyWith(isBought: bought) else i,
      ];
    });
    if (item.id != null) {
      await AppDatabase.instance.setBazarItemBought(item.id!, bought);
    }
  }

  Future<void> _addItem() async {
    final nameCtrl = TextEditingController();
    final qtyCtrl = TextEditingController();
    final priceCtrl = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('পণ্য যোগ করুন'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: const InputDecoration(labelText: 'পণ্যের নাম'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: qtyCtrl,
              decoration:
                  const InputDecoration(labelText: 'পরিমাণ (ঐচ্ছিক, যেমন ৫ কেজি)'),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: priceCtrl,
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
              decoration: const InputDecoration(
                prefixText: '৳ ',
                labelText: 'আনুমানিক দাম (ঐচ্ছিক)',
                hintText: '০',
              ),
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
            child: const Text('যোগ করুন'),
          ),
        ],
      ),
    );
    if (saved != true || _list?.id == null) return;
    final name = nameCtrl.text.trim();
    if (name.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('পণ্যের নাম লিখুন')),
        );
      }
      return;
    }
    await AppDatabase.instance.insertBazarItem(BazarItem(
      listId: _list!.id!,
      name: name,
      quantityText: qtyCtrl.text.trim(),
      estimatedPoisha: parseTakaToPoisha(priceCtrl.text) ?? 0,
    ));
    if (mounted) _load();
  }

  Future<void> _postToExpense() async {
    if (_list?.id == null || _boughtTotal <= 0) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('খরচে যোগ করবেন?'),
        content: Text(
            'কেনা পণ্যের মোট ${formatTaka(_boughtTotal)} আজকের বাজার খরচ হিসেবে যোগ হবে এবং এই তালিকা শেষ হবে।'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('বাতিল'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('খরচে যোগ করুন'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    final posted =
        await AppDatabase.instance.postBoughtBazarToExpense(_list!.id!);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(posted == null
            ? 'পোস্ট করা যায়নি, হয়তো আগেই পোস্ট হয়েছে'
            : 'খরচে যোগ হয়েছে ${formatTaka(posted)}'),
      ),
    );
    _load();
  }

  Future<void> _delete(BazarItem item) async {
    if (item.id != null) {
      await AppDatabase.instance.deleteBazarItem(item.id!);
    }
    if (mounted) _load();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('বাজার তালিকা'),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_shopping_cart),
            tooltip: 'পণ্য যোগ করুন',
            onPressed: _loading ? null : _addItem,
          ),
        ],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _hasError
              ? Center(
                  child: FilledButton(
                    onPressed: _load,
                    child: const Text('আবার চেষ্টা করুন'),
                  ),
                )
              : Column(
                  children: [
                    Expanded(
                      child: _items.isEmpty
                          ? const Center(
                              child: Padding(
                                padding: EdgeInsets.all(24),
                                child: Text(
                                  'তালিকা খালি। ওপরের যোগ বোতামে পণ্য যোগ করুন।',
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            )
                          : ListView.builder(
                              padding: const EdgeInsets.all(16),
                              itemCount: _items.length,
                              itemBuilder: (context, i) {
                                final item = _items[i];
                                return Card(
                                  child: CheckboxListTile(
                                    value: item.isBought,
                                    onChanged: (v) =>
                                        _toggle(item, v ?? false),
                                    title: Text(
                                      item.quantityText.isEmpty
                                          ? item.name
                                          : '${item.name} · ${item.quantityText}',
                                      style: TextStyle(
                                        decoration: item.isBought
                                            ? TextDecoration.lineThrough
                                            : null,
                                      ),
                                    ),
                                    secondary: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(formatTaka(item.effectivePoisha),
                                            style: const TextStyle(
                                                fontWeight: FontWeight.bold)),
                                        IconButton(
                                          icon: const Icon(
                                              Icons.delete_outline),
                                          tooltip: 'মুছুন',
                                          onPressed: () => _delete(item),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
                    if (_boughtTotal > 0)
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                        child: FilledButton.icon(
                          onPressed: _postToExpense,
                          icon: const Icon(Icons.receipt_long),
                          label: Text(
                              'কেনা পণ্য খরচে যোগ করুন (${formatTaka(_boughtTotal)})'),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.all(16),
                      child: Card(
                        color: AppColors.primaryContainer,
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text('কেনা হয়েছে ${formatTaka(_boughtTotal)}'),
                              Text('মোট ${formatTaka(_total)}',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.bold)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }
}
