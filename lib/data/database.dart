import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart' hide Transaction;

import 'models.dart';

/// স্থানীয় SQLite ডেটাবেস (অফলাইন-প্রথম)।
/// Drift-এর বদলে sqflite বেছে নেওয়া হয়েছে যাতে code generation ছাড়াই
/// ক্লাউড বিল্ডে সহজে চলে; স্কিমা architecture.md অনুযায়ী।
class AppDatabase {
  AppDatabase._();
  static final AppDatabase instance = AppDatabase._();

  Database? _db;

  Future<Database> get db async {
    _db ??= await _open();
    return _db!;
  }

  Future<Database> _open() async {
    final dir = await getDatabasesPath();
    return openDatabase(
      p.join(dir, 'pocketkhata.db'),
      version: 2,
      onUpgrade: (db, oldVersion, newVersion) async {
        if (oldVersion < 2) {
          await db.execute('ALTER TABLE bazar_lists ADD COLUMN posted_tx_id INTEGER');
          await db.execute('''
            CREATE TABLE IF NOT EXISTS baki_payments(
              id INTEGER PRIMARY KEY AUTOINCREMENT,
              baki_entry_id INTEGER NOT NULL REFERENCES baki_entries(id),
              amount_poisha INTEGER NOT NULL,
              date_ms INTEGER NOT NULL,
              note TEXT NOT NULL DEFAULT ''
            )''');
        }
      },
      onCreate: (db, version) async {
        final batch = db.batch();
        batch.execute('''
          CREATE TABLE categories(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            type TEXT NOT NULL,
            icon_code INTEGER NOT NULL DEFAULT 0,
            is_default INTEGER NOT NULL DEFAULT 0,
            sort_order INTEGER NOT NULL DEFAULT 0
          )''');
        batch.execute('''
          CREATE TABLE transactions(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            type TEXT NOT NULL,
            amount_poisha INTEGER NOT NULL,
            category_id INTEGER REFERENCES categories(id),
            date_ms INTEGER NOT NULL,
            note TEXT NOT NULL DEFAULT '',
            source TEXT NOT NULL DEFAULT 'manual'
          )''');
        batch.execute('''
          CREATE TABLE budgets(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            month TEXT NOT NULL,
            category_id INTEGER REFERENCES categories(id),
            limit_poisha INTEGER NOT NULL
          )''');
        batch.execute('''
          CREATE TABLE people(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            phone TEXT NOT NULL DEFAULT '',
            note TEXT NOT NULL DEFAULT ''
          )''');
        batch.execute('''
          CREATE TABLE baki_entries(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            person_id INTEGER NOT NULL REFERENCES people(id),
            direction TEXT NOT NULL,
            amount_poisha INTEGER NOT NULL,
            paid_poisha INTEGER NOT NULL DEFAULT 0,
            date_ms INTEGER NOT NULL,
            due_date_ms INTEGER,
            note TEXT NOT NULL DEFAULT ''
          )''');
        batch.execute('''
          CREATE TABLE bazar_lists(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            created_ms INTEGER NOT NULL,
            is_done INTEGER NOT NULL DEFAULT 0,
            posted_tx_id INTEGER
          )''');
        batch.execute('''
          CREATE TABLE baki_payments(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            baki_entry_id INTEGER NOT NULL REFERENCES baki_entries(id),
            amount_poisha INTEGER NOT NULL,
            date_ms INTEGER NOT NULL,
            note TEXT NOT NULL DEFAULT ''
          )''');
        batch.execute('''
          CREATE TABLE bazar_items(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            list_id INTEGER NOT NULL REFERENCES bazar_lists(id),
            name TEXT NOT NULL,
            quantity_text TEXT NOT NULL DEFAULT '',
            estimated_poisha INTEGER NOT NULL DEFAULT 0,
            actual_poisha INTEGER,
            is_bought INTEGER NOT NULL DEFAULT 0
          )''');
        batch.execute('''
          CREATE TABLE bills(
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            name TEXT NOT NULL,
            amount_poisha INTEGER NOT NULL,
            due_date_ms INTEGER NOT NULL,
            repeats_monthly INTEGER NOT NULL DEFAULT 0,
            remind_days_before INTEGER NOT NULL DEFAULT 1,
            last_paid_ms INTEGER
          )''');
        batch.execute('''
          CREATE TABLE settings(
            key TEXT PRIMARY KEY,
            value TEXT NOT NULL
          )''');
        await batch.commit(noResult: true);
        await _seedCategories(db);
      },
    );
  }

  Future<void> _seedCategories(Database db) async {
    const expense = ['বাজার', 'খাবার', 'যাতায়াত', 'বাসা ভাড়া', 'বিল', 'চিকিৎসা', 'শিক্ষা', 'পোশাক', 'অন্যান্য খরচ'];
    const income = ['বেতন', 'ব্যবসা', 'ফ্রিল্যান্সিং', 'অন্যান্য আয়'];
    var order = 0;
    for (final name in expense) {
      await db.insert('categories', Category(name: name, type: TxType.expense, isDefault: true, sortOrder: order++).toMap());
    }
    for (final name in income) {
      await db.insert('categories', Category(name: name, type: TxType.income, isDefault: true, sortOrder: order++).toMap());
    }
  }

  // --- আয়-খরচ ---
  Future<int> insertTransaction(Transaction tx) async =>
      (await db).insert('transactions', tx.toMap());

  Future<List<Transaction>> transactionsInMonth(DateTime month) async {
    final start = DateTime(month.year, month.month);
    final end = DateTime(month.year, month.month + 1);
    final rows = await (await db).query(
      'transactions',
      where: 'date_ms >= ? AND date_ms < ?',
      whereArgs: [start.millisecondsSinceEpoch, end.millisecondsSinceEpoch],
      orderBy: 'date_ms DESC',
    );
    return rows.map(Transaction.fromMap).toList();
  }

  Future<List<Category>> categories(TxType type) async {
    final rows = await (await db).query(
      'categories',
      where: 'type = ?',
      whereArgs: [type.name],
      orderBy: 'sort_order',
    );
    return rows.map(Category.fromMap).toList();
  }

  Future<Map<int, String>> categoryNames() async {
    final rows = await (await db).query('categories', columns: ['id', 'name']);
    return {for (final r in rows) r['id'] as int: r['name'] as String};
  }

  Future<List<Transaction>> recentTransactions({int limit = 5}) async {
    final rows = await (await db).query('transactions',
        orderBy: 'date_ms DESC', limit: limit);
    return rows.map(Transaction.fromMap).toList();
  }

  Future<void> deleteTransaction(int id) async =>
      (await db).delete('transactions', where: 'id = ?', whereArgs: [id]);

  /// নির্দিষ্ট মাসে আয় বা খরচের মোট (পয়সায়)।
  Future<int> totalInMonth(TxType type, DateTime month) async {
    final start = DateTime(month.year, month.month);
    final end = DateTime(month.year, month.month + 1);
    final rows = await (await db).rawQuery(
      'SELECT COALESCE(SUM(amount_poisha),0) AS total FROM transactions '
      'WHERE type = ? AND date_ms >= ? AND date_ms < ?',
      [type.name, start.millisecondsSinceEpoch, end.millisecondsSinceEpoch],
    );
    return (rows.first['total'] as num).toInt();
  }

  // --- বাজেট ---
  static String monthKey(DateTime m) =>
      '${m.year.toString().padLeft(4, '0')}-${m.month.toString().padLeft(2, '0')}';

  Future<List<Budget>> budgetsInMonth(DateTime month) async {
    final rows = await (await db).query('budgets',
        where: 'month = ?', whereArgs: [monthKey(month)]);
    return rows
        .map((r) => Budget(
              id: r['id'] as int?,
              month: r['month'] as String,
              categoryId: r['category_id'] as int?,
              limitPoisha: r['limit_poisha'] as int,
            ))
        .toList();
  }

  /// বাজেট বসানো/বদলানো। categoryId null হলে মোট বাজেট।
  Future<void> setBudget(DateTime month, int limitPoisha,
      {int? categoryId}) async {
    final database = await db;
    final key = monthKey(month);
    final existing = await database.query('budgets',
        where: categoryId == null
            ? 'month = ? AND category_id IS NULL'
            : 'month = ? AND category_id = ?',
        whereArgs: categoryId == null ? [key] : [key, categoryId]);
    final values = {
      'month': key,
      'category_id': categoryId,
      'limit_poisha': limitPoisha,
    };
    if (existing.isEmpty) {
      await database.insert('budgets', values);
    } else {
      await database.update('budgets', values,
          where: 'id = ?', whereArgs: [existing.first['id']]);
    }
  }

  Future<void> deleteBudget(int id) async =>
      (await db).delete('budgets', where: 'id = ?', whereArgs: [id]);

  // --- বাকি খাতা ---
  Future<List<PersonBalance>> peopleWithBalance() async {
    final rows = await (await db).rawQuery('''
      SELECT p.id, p.name, p.phone, p.note,
        COALESCE(SUM(CASE WHEN b.direction = 'receivable'
          THEN b.amount_poisha - b.paid_poisha ELSE 0 END), 0) AS receivable,
        COALESCE(SUM(CASE WHEN b.direction = 'payable'
          THEN b.amount_poisha - b.paid_poisha ELSE 0 END), 0) AS payable
      FROM people p
      LEFT JOIN baki_entries b ON b.person_id = p.id
      GROUP BY p.id
      ORDER BY p.name
    ''');
    return rows
        .map((r) => PersonBalance(
              person: Person(
                id: r['id'] as int,
                name: r['name'] as String,
                phone: (r['phone'] as String?) ?? '',
                note: (r['note'] as String?) ?? '',
              ),
              receivablePoisha: (r['receivable'] as num).toInt(),
              payablePoisha: (r['payable'] as num).toInt(),
            ))
        .toList();
  }

  /// একই নামের ব্যক্তি থাকলে তার id, না থাকলে নতুন বানিয়ে id।
  Future<int> personIdByName(String name) async {
    final database = await db;
    final rows = await database.query('people',
        where: 'name = ?', whereArgs: [name.trim()], limit: 1);
    if (rows.isNotEmpty) return rows.first['id'] as int;
    return database.insert('people', {'name': name.trim()});
  }

  Future<int> insertBaki(BakiEntry entry) async => (await db).insert(
        'baki_entries',
        {
          'person_id': entry.personId,
          'direction': entry.direction.name,
          'amount_poisha': entry.amountPoisha,
          'paid_poisha': entry.paidPoisha,
          'date_ms': entry.date.millisecondsSinceEpoch,
          'due_date_ms': entry.dueDate?.millisecondsSinceEpoch,
          'note': entry.note,
        },
      );

  // --- বাজার তালিকা ---
  /// চলতি (শেষ না হওয়া) বাজার তালিকা; না থাকলে নতুন বানায়।
  Future<BazarList> activeBazarList() async {
    final database = await db;
    final rows = await database.query('bazar_lists',
        where: 'is_done = 0', orderBy: 'created_ms DESC', limit: 1);
    if (rows.isNotEmpty) {
      final r = rows.first;
      return BazarList(
        id: r['id'] as int,
        name: r['name'] as String,
        createdAt: DateTime.fromMillisecondsSinceEpoch(r['created_ms'] as int),
        postedTxId: r['posted_tx_id'] as int?,
      );
    }
    final now = DateTime.now();
    final id = await database.insert('bazar_lists', {
      'name': 'বাজারের তালিকা',
      'created_ms': now.millisecondsSinceEpoch,
      'is_done': 0,
    });
    return BazarList(id: id, name: 'বাজারের তালিকা', createdAt: now);
  }

  Future<List<BazarItem>> bazarItems(int listId) async {
    final rows = await (await db).query('bazar_items',
        where: 'list_id = ?', whereArgs: [listId], orderBy: 'id');
    return rows
        .map((r) => BazarItem(
              id: r['id'] as int,
              listId: r['list_id'] as int,
              name: r['name'] as String,
              quantityText: (r['quantity_text'] as String?) ?? '',
              estimatedPoisha: (r['estimated_poisha'] as int?) ?? 0,
              actualPoisha: r['actual_poisha'] as int?,
              isBought: r['is_bought'] == 1,
            ))
        .toList();
  }

  Future<int> insertBazarItem(BazarItem item) async =>
      (await db).insert('bazar_items', {
        'list_id': item.listId,
        'name': item.name,
        'quantity_text': item.quantityText,
        'estimated_poisha': item.estimatedPoisha,
        'actual_poisha': item.actualPoisha,
        'is_bought': item.isBought ? 1 : 0,
      });

  Future<void> setBazarItemBought(int id, bool bought) async => (await db)
      .update('bazar_items', {'is_bought': bought ? 1 : 0},
          where: 'id = ?', whereArgs: [id]);

  Future<void> deleteBazarItem(int id) async =>
      (await db).delete('bazar_items', where: 'id = ?', whereArgs: [id]);

  // --- রিপোর্ট ---
  Future<List<CategoryExpense>> expenseByCategory(DateTime month) async {
    final start = DateTime(month.year, month.month);
    final end = DateTime(month.year, month.month + 1);
    final rows = await (await db).rawQuery('''
      SELECT t.category_id AS cid,
             COALESCE(c.name, 'ক্যাটাগরি ছাড়া') AS cname,
             SUM(t.amount_poisha) AS total
      FROM transactions t
      LEFT JOIN categories c ON c.id = t.category_id
      WHERE t.type = 'expense' AND t.date_ms >= ? AND t.date_ms < ?
      GROUP BY t.category_id
      ORDER BY total DESC
    ''', [start.millisecondsSinceEpoch, end.millisecondsSinceEpoch]);
    return rows
        .map((r) => CategoryExpense(
              categoryId: r['cid'] as int?,
              categoryName: r['cname'] as String,
              totalPoisha: (r['total'] as num).toInt(),
            ))
        .toList();
  }

  // --- বাকি আংশিক শোধ ---
  Future<List<BakiEntry>> bakiEntriesForPerson(int personId) async {
    final rows = await (await db).query('baki_entries',
        where: 'person_id = ?', whereArgs: [personId], orderBy: 'date_ms DESC');
    return rows
        .map((r) => BakiEntry(
              id: r['id'] as int,
              personId: r['person_id'] as int,
              direction: BakiDirection.values.byName(r['direction'] as String),
              amountPoisha: r['amount_poisha'] as int,
              paidPoisha: (r['paid_poisha'] as int?) ?? 0,
              date: DateTime.fromMillisecondsSinceEpoch(r['date_ms'] as int),
              dueDate: r['due_date_ms'] == null
                  ? null
                  : DateTime.fromMillisecondsSinceEpoch(r['due_date_ms'] as int),
              note: (r['note'] as String?) ?? '',
            ))
        .toList();
  }

  /// আংশিক শোধ যোগ করে; বাকির বেশি শোধ হলে বাকি পর্যন্তই নেয়।
  /// ফেরত: আসলে যত পয়সা শোধ ধরা হলো।
  Future<int> addBakiPayment(int bakiEntryId, int amountPoisha,
      {String note = ''}) async {
    final database = await db;
    return database.transaction((txn) async {
      final rows = await txn.query('baki_entries',
          where: 'id = ?', whereArgs: [bakiEntryId], limit: 1);
      if (rows.isEmpty) return 0;
      final amount = rows.first['amount_poisha'] as int;
      final paid = (rows.first['paid_poisha'] as int?) ?? 0;
      final remaining = amount - paid;
      if (remaining <= 0 || amountPoisha <= 0) return 0;
      final applied = amountPoisha > remaining ? remaining : amountPoisha;
      await txn.insert('baki_payments', {
        'baki_entry_id': bakiEntryId,
        'amount_poisha': applied,
        'date_ms': DateTime.now().millisecondsSinceEpoch,
        'note': note,
      });
      await txn.update('baki_entries', {'paid_poisha': paid + applied},
          where: 'id = ?', whereArgs: [bakiEntryId]);
      return applied;
    });
  }

  Future<List<BakiPayment>> bakiPayments(int bakiEntryId) async {
    final rows = await (await db).query('baki_payments',
        where: 'baki_entry_id = ?',
        whereArgs: [bakiEntryId],
        orderBy: 'date_ms DESC');
    return rows
        .map((r) => BakiPayment(
              id: r['id'] as int,
              bakiEntryId: r['baki_entry_id'] as int,
              amountPoisha: r['amount_poisha'] as int,
              date: DateTime.fromMillisecondsSinceEpoch(r['date_ms'] as int),
              note: (r['note'] as String?) ?? '',
            ))
        .toList();
  }

  // --- বাজারের কেনা পণ্য খরচে পোস্ট ---
  /// টিক দেওয়া পণ্যের মোট একবারে খরচ হিসেবে যোগ করে ও তালিকা শেষ করে।
  /// আগেই পোস্ট হয়ে থাকলে বা কেনা পণ্য না থাকলে null ফেরত দেয়।
  Future<int?> postBoughtBazarToExpense(int listId) async {
    final database = await db;
    return database.transaction((txn) async {
      final lists = await txn.query('bazar_lists',
          where: 'id = ?', whereArgs: [listId], limit: 1);
      if (lists.isEmpty || lists.first['posted_tx_id'] != null) return null;
      final items = await txn.query('bazar_items',
          where: 'list_id = ? AND is_bought = 1', whereArgs: [listId]);
      if (items.isEmpty) return null;
      var total = 0;
      for (final i in items) {
        total += (i['actual_poisha'] as int?) ??
            ((i['estimated_poisha'] as int?) ?? 0);
      }
      if (total <= 0) return null;
      final cats = await txn.query('categories',
          where: "name = ? AND type = 'expense'",
          whereArgs: ['বাজার'],
          limit: 1);
      final txId = await txn.insert('transactions', {
        'type': TxType.expense.name,
        'amount_poisha': total,
        'category_id': cats.isEmpty ? null : cats.first['id'],
        'date_ms': DateTime.now().millisecondsSinceEpoch,
        'note': 'বাজার তালিকা থেকে',
        'source': 'bazar',
      });
      await txn.update(
          'bazar_lists', {'is_done': 1, 'posted_tx_id': txId},
          where: 'id = ?', whereArgs: [listId]);
      return total;
    });
  }

  // --- বিল রিমাইন্ডার ---
  Future<List<Bill>> bills() async {
    final rows = await (await db).query('bills', orderBy: 'due_date_ms');
    return rows.map(Bill.fromMap).toList();
  }

  Future<int> insertBill(Bill bill) async =>
      (await db).insert('bills', bill.toMap());

  Future<void> updateBill(Bill bill) async => (await db)
      .update('bills', bill.toMap(), where: 'id = ?', whereArgs: [bill.id]);

  Future<void> deleteBill(int id) async =>
      (await db).delete('bills', where: 'id = ?', whereArgs: [id]);

  /// বিল পরিশোধ চিহ্নিত করে। প্রতি মাসের বিল হলে শেষ তারিখ পরের মাসে যায়।
  /// চাইলে খরচ হিসেবেও যোগ হয় (source: bill)।
  Future<void> markBillPaid(Bill bill, {bool addExpense = true}) async {
    final database = await db;
    final now = DateTime.now();
    await database.transaction((txn) async {
      if (addExpense) {
        final cats = await txn.query('categories',
            where: "name = ? AND type = 'expense'",
            whereArgs: ['বিল'],
            limit: 1);
        await txn.insert('transactions', {
          'type': TxType.expense.name,
          'amount_poisha': bill.amountPoisha,
          'category_id': cats.isEmpty ? null : cats.first['id'],
          'date_ms': now.millisecondsSinceEpoch,
          'note': bill.name,
          'source': 'bill',
        });
      }
      final nextDue = bill.repeatsMonthly
          ? DateTime(bill.dueDate.year, bill.dueDate.month + 1, bill.dueDate.day)
          : bill.dueDate;
      await txn.update(
        'bills',
        {
          'due_date_ms': nextDue.millisecondsSinceEpoch,
          'last_paid_ms': now.millisecondsSinceEpoch,
        },
        where: 'id = ?',
        whereArgs: [bill.id],
      );
    });
  }

  // --- সেটিংস ---
  Future<String?> setting(String key) async {
    final rows = await (await db)
        .query('settings', where: 'key = ?', whereArgs: [key], limit: 1);
    return rows.isEmpty ? null : rows.first['value'] as String;
  }

  Future<void> setSetting(String key, String value) async =>
      (await db).insert('settings', {'key': key, 'value': value},
          conflictAlgorithm: ConflictAlgorithm.replace);

  // --- ব্যাকআপ ---
  static const backupTables = [
    'categories',
    'transactions',
    'budgets',
    'people',
    'baki_entries',
    'baki_payments',
    'bazar_lists',
    'bazar_items',
    'bills',
    'settings',
  ];

  Future<Map<String, List<Map<String, Object?>>>> exportAllTables() async {
    final database = await db;
    final out = <String, List<Map<String, Object?>>>{};
    for (final table in backupTables) {
      out[table] = await database.query(table);
    }
    return out;
  }

  /// ব্যাকআপ আমদানি: সব টেবিল মুছে ব্যাকআপের তথ্য বসায় (এক transaction-এ)।
  Future<void> importAllTables(
      Map<String, List<Map<String, Object?>>> data) async {
    final database = await db;
    await database.transaction((txn) async {
      for (final table in backupTables.reversed) {
        await txn.delete(table);
      }
      for (final table in backupTables) {
        for (final row in data[table] ?? const <Map<String, Object?>>[]) {
          await txn.insert(table, row,
              conflictAlgorithm: ConflictAlgorithm.replace);
        }
      }
    });
  }

  Future<List<Transaction>> allTransactions() async {
    final rows =
        await (await db).query('transactions', orderBy: 'date_ms DESC');
    return rows.map(Transaction.fromMap).toList();
  }
}
