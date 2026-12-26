/// ডেটা মডেল। টাকার সব পরিমাণ পয়সায় int।
library;

enum TxType { income, expense }

enum BakiDirection { receivable, payable } // পাব / দেব

class Category {
  const Category({
    this.id,
    required this.name,
    required this.type,
    this.iconCode = 0,
    this.isDefault = false,
    this.sortOrder = 0,
  });
  final int? id;
  final String name;
  final TxType type;
  final int iconCode;
  final bool isDefault;
  final int sortOrder;

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'type': type.name,
        'icon_code': iconCode,
        'is_default': isDefault ? 1 : 0,
        'sort_order': sortOrder,
      };

  factory Category.fromMap(Map<String, Object?> m) => Category(
        id: m['id'] as int?,
        name: m['name'] as String,
        type: TxType.values.byName(m['type'] as String),
        iconCode: (m['icon_code'] as int?) ?? 0,
        isDefault: m['is_default'] == 1,
        sortOrder: (m['sort_order'] as int?) ?? 0,
      );
}

class Transaction {
  const Transaction({
    this.id,
    required this.type,
    required this.amountPoisha,
    this.categoryId,
    required this.date,
    this.note = '',
    this.source = 'manual', // manual | bazar | bill | baki
  });
  final int? id;
  final TxType type;
  final int amountPoisha;
  final int? categoryId;
  final DateTime date;
  final String note;
  final String source;

  Map<String, Object?> toMap() => {
        'id': id,
        'type': type.name,
        'amount_poisha': amountPoisha,
        'category_id': categoryId,
        'date_ms': date.millisecondsSinceEpoch,
        'note': note,
        'source': source,
      };

  factory Transaction.fromMap(Map<String, Object?> m) => Transaction(
        id: m['id'] as int?,
        type: TxType.values.byName(m['type'] as String),
        amountPoisha: m['amount_poisha'] as int,
        categoryId: m['category_id'] as int?,
        date: DateTime.fromMillisecondsSinceEpoch(m['date_ms'] as int),
        note: (m['note'] as String?) ?? '',
        source: (m['source'] as String?) ?? 'manual',
      );
}

class Budget {
  const Budget({
    this.id,
    required this.month, // YYYY-MM
    this.categoryId, // null হলে মোট বাজেট
    required this.limitPoisha,
  });
  final int? id;
  final String month;
  final int? categoryId;
  final int limitPoisha;
}

class Person {
  const Person({this.id, required this.name, this.phone = '', this.note = ''});
  final int? id;
  final String name;
  final String phone;
  final String note;
}

class BakiEntry {
  const BakiEntry({
    this.id,
    required this.personId,
    required this.direction,
    required this.amountPoisha,
    this.paidPoisha = 0,
    required this.date,
    this.dueDate,
    this.note = '',
  });
  final int? id;
  final int personId;
  final BakiDirection direction;
  final int amountPoisha;
  final int paidPoisha;
  final DateTime date;
  final DateTime? dueDate;
  final String note;

  int get remainingPoisha => amountPoisha - paidPoisha;
  bool get isSettled => remainingPoisha <= 0;

  BakiEntry copyWith({int? paidPoisha}) => BakiEntry(
        id: id,
        personId: personId,
        direction: direction,
        amountPoisha: amountPoisha,
        paidPoisha: paidPoisha ?? this.paidPoisha,
        date: date,
        dueDate: dueDate,
        note: note,
      );
}

class BazarList {
  const BazarList({
    this.id,
    required this.name,
    required this.createdAt,
    this.isDone = false,
    this.postedTxId,
  });
  final int? id;
  final String name;
  final DateTime createdAt;
  final bool isDone;

  /// খরচে পোস্ট হয়ে থাকলে সেই হিসাবের id (দুবার পোস্ট ঠেকাতে)।
  final int? postedTxId;
}

class BazarItem {
  const BazarItem({
    this.id,
    required this.listId,
    required this.name,
    this.quantityText = '',
    this.estimatedPoisha = 0,
    this.actualPoisha,
    this.isBought = false,
  });
  final int? id;
  final int listId;
  final String name;
  final String quantityText;
  final int estimatedPoisha;
  final int? actualPoisha;
  final bool isBought;

  int get effectivePoisha => actualPoisha ?? estimatedPoisha;

  BazarItem copyWith({bool? isBought, int? actualPoisha}) => BazarItem(
        id: id,
        listId: listId,
        name: name,
        quantityText: quantityText,
        estimatedPoisha: estimatedPoisha,
        actualPoisha: actualPoisha ?? this.actualPoisha,
        isBought: isBought ?? this.isBought,
      );
}

/// ব্যক্তি অনুযায়ী বাকির সারসংক্ষেপ (ডেটাবেসের JOIN থেকে)।
class PersonBalance {
  const PersonBalance({
    required this.person,
    required this.receivablePoisha, // আমি পাব
    required this.payablePoisha, // আমি দেব
  });
  final Person person;
  final int receivablePoisha;
  final int payablePoisha;
  int get netPoisha => receivablePoisha - payablePoisha;
}

/// ক্যাটাগরি অনুযায়ী মাসের খরচ (রিপোর্টের জন্য)।
class CategoryExpense {
  const CategoryExpense({
    required this.categoryId,
    required this.categoryName,
    required this.totalPoisha,
  });
  final int? categoryId;
  final String categoryName;
  final int totalPoisha;
}

class Bill {
  const Bill({
    this.id,
    required this.name,
    required this.amountPoisha,
    required this.dueDate,
    this.repeatsMonthly = false,
    this.remindDaysBefore = 1,
    this.lastPaidDate,
  });
  final int? id;
  final String name;
  final int amountPoisha;
  final DateTime dueDate;
  final bool repeatsMonthly;
  final int remindDaysBefore;
  final DateTime? lastPaidDate;

  bool get isPaidForCurrentDue =>
      lastPaidDate != null && !lastPaidDate!.isBefore(dueDate);

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'amount_poisha': amountPoisha,
        'due_date_ms': dueDate.millisecondsSinceEpoch,
        'repeats_monthly': repeatsMonthly ? 1 : 0,
        'remind_days_before': remindDaysBefore,
        'last_paid_ms': lastPaidDate?.millisecondsSinceEpoch,
      };

  factory Bill.fromMap(Map<String, Object?> m) => Bill(
        id: m['id'] as int?,
        name: m['name'] as String,
        amountPoisha: m['amount_poisha'] as int,
        dueDate: DateTime.fromMillisecondsSinceEpoch(m['due_date_ms'] as int),
        repeatsMonthly: m['repeats_monthly'] == 1,
        remindDaysBefore: (m['remind_days_before'] as int?) ?? 1,
        lastPaidDate: m['last_paid_ms'] == null
            ? null
            : DateTime.fromMillisecondsSinceEpoch(m['last_paid_ms'] as int),
      );

  Bill copyWith({DateTime? dueDate, DateTime? lastPaidDate}) => Bill(
        id: id,
        name: name,
        amountPoisha: amountPoisha,
        dueDate: dueDate ?? this.dueDate,
        repeatsMonthly: repeatsMonthly,
        remindDaysBefore: remindDaysBefore,
        lastPaidDate: lastPaidDate ?? this.lastPaidDate,
      );
}

/// বাকির আংশিক শোধের রেকর্ড।
class BakiPayment {
  const BakiPayment({
    this.id,
    required this.bakiEntryId,
    required this.amountPoisha,
    required this.date,
    this.note = '',
  });
  final int? id;
  final int bakiEntryId;
  final int amountPoisha;
  final DateTime date;
  final String note;
}
