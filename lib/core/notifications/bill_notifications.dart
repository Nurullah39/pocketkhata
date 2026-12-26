import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;

import '../../data/database.dart';
import '../../data/models.dart';
import '../utils/bangla_number.dart';

/// বিলের নোটিফিকেশন (flutter_local_notifications 23.x, pub.dev-এ
/// যাচাই ২০২৬-১২-২৬)।
///
/// - বিলের শেষ তারিখের [Bill.remindDaysBefore] দিন আগে সকাল ৯টায় রিমাইন্ডার।
/// - exact alarm ব্যবহার করা হয়নি (inexact), তাই SCHEDULE_EXACT_ALARM /
///   USE_EXACT_ALARM অনুমতি লাগবে না এবং Play Store-এর exact alarm
///   নীতির ঝামেলা নেই। নোটিফিকেশন কয়েক মিনিট এদিক-ওদিক হতে পারে।
/// - Android 13+-এ POST_NOTIFICATIONS অনুমতি ব্যবহারকারীর কাজের
///   (বিল যোগ) সময় চাওয়া হয়, অ্যাপ শুরুতেই নয়।
/// - সময় অঞ্চল আপাতত Asia/Dhaka ধরা হয়েছে (লক্ষ্য ব্যবহারকারী
///   বাংলাদেশে; দেশে DST নেই)। অন্য দেশের ব্যবহারকারীর জন্য পরে
///   ডিভাইসের সময় অঞ্চল পড়ার ব্যবস্থা যোগ করতে হবে।
/// - AndroidManifest-এ RECEIVE_BOOT_COMPLETED অনুমতি ও
///   ScheduledNotificationReceiver / ScheduledNotificationBootReceiver
///   লাগবে — `tool/patch_android.py` বিল্ডের সময় বসিয়ে দেয়,
///   বিস্তারিত README-তে।
abstract final class BillNotifications {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _initialized = false;

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'bill_reminders',
      'বিল রিমাইন্ডার',
      channelDescription: 'বিলের শেষ তারিখের আগে মনে করিয়ে দেয়',
      importance: Importance.defaultImportance,
      priority: Priority.defaultPriority,
    ),
  );

  /// অ্যাপ শুরুতে একবার। ব্যর্থ হলেও অ্যাপ চলবে (নোটিফিকেশন ছাড়া)।
  static Future<void> initialize() async {
    if (_initialized) return;
    try {
      tz_data.initializeTimeZones();
      tz.setLocalLocation(tz.getLocation('Asia/Dhaka'));
      await _plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        ),
      );
      _initialized = true;
    } catch (_) {
      // নোটিফিকেশন চালু না হলেও মূল অ্যাপের কাজ থামবে না।
      _initialized = false;
    }
  }

  /// Android 13+-এর নোটিফিকেশন অনুমতি চায়। অনুমতি মিললে true।
  /// ব্যবহারকারীর কোনো কাজের (যেমন বিল যোগ) পরেই ডাকতে হবে।
  static Future<bool> requestPermission() async {
    await initialize();
    if (!_initialized) return false;
    try {
      final android = _plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>();
      return await android?.requestNotificationsPermission() ?? false;
    } catch (_) {
      return false;
    }
  }

  static int _notificationId(int billId) => 100000 + billId;

  /// একটি বিলের রিমাইন্ডার schedule করে (আগেরটা বাতিল করে)।
  static Future<void> scheduleFor(Bill bill) async {
    await initialize();
    if (!_initialized || bill.id == null) return;
    try {
      await _plugin.cancel(id: _notificationId(bill.id!));
      if (!bill.repeatsMonthly && bill.isPaidForCurrentDue) return;

      final now = DateTime.now();
      var due = bill.dueDate;
      // মাসিক বিলের তারিখ পেরিয়ে গেলে পরের মাসের তারিখ ধরা হয়।
      while (bill.repeatsMonthly &&
          DateTime(due.year, due.month, due.day)
              .isBefore(DateTime(now.year, now.month, now.day))) {
        due = DateTime(due.year, due.month + 1, due.day);
      }

      var remindAt = DateTime(
        due.year,
        due.month,
        due.day - bill.remindDaysBefore,
        9,
      );
      if (!remindAt.isAfter(now)) {
        // রিমাইন্ডারের সময় পেরিয়ে গেছে কিন্তু বিলের তারিখ বাকি থাকলে
        // একটু পরেই জানিয়ে দেওয়া হয়; তারিখও পেরিয়ে গেলে কিছু নয়।
        final dueDay = DateTime(due.year, due.month, due.day, 23, 59);
        if (!dueDay.isAfter(now)) return;
        remindAt = now.add(const Duration(minutes: 1));
      }

      await _plugin.zonedSchedule(
        id: _notificationId(bill.id!),
        title: 'বিলের তারিখ আসছে: ${bill.name}',
        body: '${formatTaka(bill.amountPoisha)} · শেষ তারিখ '
            '${toBanglaDigits('${due.day}/${due.month}/${due.year}')}',
        scheduledDate: tz.TZDateTime.from(remindAt, tz.local),
        notificationDetails: _details,
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        payload: 'bill:${bill.id}',
      );
    } catch (_) {
      // অনুমতি না থাকলে বা প্ল্যাটফর্মে সমস্যা হলে চুপচাপ বাদ।
    }
  }

  static Future<void> cancelFor(int billId) async {
    await initialize();
    if (!_initialized) return;
    try {
      await _plugin.cancel(id: _notificationId(billId));
    } catch (_) {
      // বাতিল ব্যর্থ হলেও অ্যাপের কাজ থামবে না।
    }
  }

  /// ডেটাবেসের সব বিলের রিমাইন্ডার নতুন করে সাজায়।
  /// অ্যাপ শুরুতে ও বিল পরিশোধের পরে ডাকা হয়, যাতে মাসিক বিলের
  /// পরের মাসের রিমাইন্ডারও তৈরি থাকে।
  static Future<void> syncAll() async {
    try {
      final bills = await AppDatabase.instance.bills();
      for (final bill in bills) {
        await scheduleFor(bill);
      }
    } catch (_) {
      // ডেটাবেস/নোটিফিকেশনে সমস্যা হলে মূল অ্যাপ চলতে থাকবে।
    }
  }
}
