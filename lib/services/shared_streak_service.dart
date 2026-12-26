import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:streak/core/database/local_store.dart';

class SharedStreakData {
  final String code;
  final String title;
  final String emoji;
  final int colorValue;
  final int daysPerWeek;
  final List<int> scheduleWeekdays;
  final String interval;
  final int focusMinutes;
  final int focusBreakMinutes;
  final String creatorName;
  final String? partnerName;
  final int streakCount;
  final String? creatorLastDay;
  final String? partnerLastDay;
  final List<String> creatorWeekDays;
  final List<String> partnerWeekDays;
  final String weekKey;
  final String monthKey;
  final List<String> creatorOffDays;
  final List<String> partnerOffDays;
  final String focusDayKey;
  final int creatorFocusSecondsToday;
  final int partnerFocusSecondsToday;
  final int creatorFocusSecondsTotal;
  final int partnerFocusSecondsTotal;
  final int? lastNudgeMs;
  final String? lastNudgeBy;

  static const int maxOffDaysPerMonth = 4;

  SharedStreakData({
    required this.code,
    required this.title,
    required this.emoji,
    required this.colorValue,
    required this.daysPerWeek,
    required this.scheduleWeekdays,
    required this.interval,
    required this.focusMinutes,
    required this.focusBreakMinutes,
    required this.creatorName,
    this.partnerName,
    required this.streakCount,
    this.creatorLastDay,
    this.partnerLastDay,
    required this.creatorWeekDays,
    required this.partnerWeekDays,
    required this.weekKey,
    required this.monthKey,
    required this.creatorOffDays,
    required this.partnerOffDays,
    required this.focusDayKey,
    required this.creatorFocusSecondsToday,
    required this.partnerFocusSecondsToday,
    required this.creatorFocusSecondsTotal,
    required this.partnerFocusSecondsTotal,
    this.lastNudgeMs,
    this.lastNudgeBy,
  });

  bool isCreatorDoneToday(String today) => creatorLastDay == today;
  bool isPartnerDoneToday(String today) => partnerLastDay == today;

  bool isCreatorOffToday(String today, String currentMonth) =>
      monthKey == currentMonth && creatorOffDays.contains(today);

  bool isPartnerOffToday(String today, String currentMonth) =>
      monthKey == currentMonth && partnerOffDays.contains(today);

  int creatorOffDaysUsed(String currentMonth) =>
      monthKey == currentMonth ? creatorOffDays.length : 0;

  int partnerOffDaysUsed(String currentMonth) =>
      monthKey == currentMonth ? partnerOffDays.length : 0;

  int creatorOffDaysLeft(String currentMonth) =>
      (maxOffDaysPerMonth - creatorOffDaysUsed(currentMonth)).clamp(0, maxOffDaysPerMonth);

  int partnerOffDaysLeft(String currentMonth) =>
      (maxOffDaysPerMonth - partnerOffDaysUsed(currentMonth)).clamp(0, maxOffDaysPerMonth);

  int creatorCountThisWeek(String currentWeek) =>
      weekKey == currentWeek ? creatorWeekDays.length : 0;

  int creatorTodaySec(String today) => focusDayKey == today ? creatorFocusSecondsToday : 0;
  int partnerTodaySec(String today) => focusDayKey == today ? partnerFocusSecondsToday : 0;

  int partnerCountThisWeek(String currentWeek) =>
      weekKey == currentWeek ? partnerWeekDays.length : 0;

  factory SharedStreakData.fromMap(String code, Map<String, dynamic> map) {
    final cDays = (map['creatorWeekDays'] as List?)?.cast<String>() ?? [];
    final pDays = (map['partnerWeekDays'] as List?)?.cast<String>() ?? [];
    final wDays = (map['scheduleWeekdays'] as List?)?.cast<int>() ?? const [];
    final cOff = (map['creatorOffDays'] as List?)?.cast<String>() ?? [];
    final pOff = (map['partnerOffDays'] as List?)?.cast<String>() ?? [];
    return SharedStreakData(
      code: code,
      title: (map['title'] ?? 'Ortak Seri') as String,
      emoji: (map['emoji'] ?? '🔥') as String,
      colorValue: (map['colorValue'] ?? 0xFFE91E63) as int,
      daysPerWeek: (map['daysPerWeek'] ?? 7) as int,
      scheduleWeekdays: wDays,
      interval: (map['interval'] ?? 'daily') as String,
      focusMinutes: (map['focusMinutes'] ?? 0) as int,
      focusBreakMinutes: (map['focusBreakMinutes'] ?? 0) as int,
      creatorName: (map['creatorName'] ?? 'Ben') as String,
      partnerName: map['partnerName'] as String?,
      streakCount: (map['streakCount'] ?? 0) as int,
      creatorLastDay: map['creatorLastDay'] as String?,
      partnerLastDay: map['partnerLastDay'] as String?,
      creatorWeekDays: cDays,
      partnerWeekDays: pDays,
      weekKey: (map['weekKey'] ?? '') as String,
      monthKey: (map['monthKey'] ?? '') as String,
      creatorOffDays: cOff,
      partnerOffDays: pOff,
      focusDayKey: (map['focusDayKey'] ?? '') as String,
      creatorFocusSecondsToday: (map['creatorFocusSecondsToday'] ?? 0) as int,
      partnerFocusSecondsToday: (map['partnerFocusSecondsToday'] ?? 0) as int,
      creatorFocusSecondsTotal: (map['creatorFocusSecondsTotal'] ?? 0) as int,
      partnerFocusSecondsTotal: (map['partnerFocusSecondsTotal'] ?? 0) as int,
      lastNudgeMs: map['lastNudgeMs'] as int?,
      lastNudgeBy: map['lastNudgeBy'] as String?,
    );
  }
}

class SharedStreakService {
  static final FirebaseFirestore _db = FirebaseFirestore.instance;
  static const _collection = 'shared_streaks';

  static String todayKey([DateTime? date]) {
    final d = date ?? DateTime.now();
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  static String yesterdayKey() {
    final d = DateTime.now().subtract(const Duration(days: 1));
    return todayKey(d);
  }

  static String currentWeekKey([DateTime? date]) {
    final d = date ?? DateTime.now();
    final monday = d.subtract(Duration(days: d.weekday - 1));
    return todayKey(monday);
  }

  static String currentMonthKey([DateTime? date]) {
    final d = date ?? DateTime.now();
    return '${d.year}-${d.month.toString().padLeft(2, '0')}';
  }

  static String _generateCode() {
    const chars = 'ABCDEFGHJKLMNPQRSTUVWXYZ23456789';
    final rand = Random.secure();
    return List.generate(6, (_) => chars[rand.nextInt(chars.length)]).join();
  }

  static String? get savedCode {
    final code = LocalStore.setting('sharedStreakCode', '');
    return code.isNotEmpty ? code : null;
  }

  static bool get isCreator =>
      LocalStore.setting('sharedStreakRole', '') == 'creator';

  static String get savedName => LocalStore.setting('sharedStreakName', '');

  static Future<void> _saveSession({
    required String code,
    required String role,
    required String name,
  }) async {
    await LocalStore.writeSetting('sharedStreakCode', code);
    await LocalStore.writeSetting('sharedStreakRole', role);
    await LocalStore.writeSetting('sharedStreakName', name);
  }

  static Future<void> leaveRoom() async {
    await LocalStore.writeSetting('sharedStreakCode', '');
    await LocalStore.writeSetting('sharedStreakRole', '');
  }

  static Future<String> createRoom({
    required String title,
    required String myName,
    String emoji = '🔥',
    int colorValue = 0xFFE91E63,
    int daysPerWeek = 7,
    List<int> scheduleWeekdays = const [],
    String interval = 'daily',
    int focusMinutes = 0,
    int focusBreakMinutes = 0,
  }) async {
    final code = _generateCode();
    final cleanName = myName.trim();
    await _db.collection(_collection).doc(code).set({
      'title': title.trim(),
      'emoji': emoji,
      'colorValue': colorValue,
      'daysPerWeek': daysPerWeek.clamp(1, 7),
      'scheduleWeekdays': scheduleWeekdays,
      'interval': interval,
      'focusMinutes': focusMinutes,
      'focusBreakMinutes': focusBreakMinutes,
      'creatorName': cleanName,
      'partnerName': null,
      'streakCount': 0,
      'creatorLastDay': null,
      'partnerLastDay': null,
      'weekKey': currentWeekKey(),
      'creatorWeekDays': <String>[],
      'partnerWeekDays': <String>[],
      'monthKey': currentMonthKey(),
      'creatorOffDays': <String>[],
      'partnerOffDays': <String>[],
      'focusDayKey': todayKey(),
      'creatorFocusSecondsToday': 0,
      'partnerFocusSecondsToday': 0,
      'creatorFocusSecondsTotal': 0,
      'partnerFocusSecondsTotal': 0,
      'lastNudgeMs': null,
      'lastNudgeBy': null,
      'createdAt': FieldValue.serverTimestamp(),
    });
    await _saveSession(code: code, role: 'creator', name: cleanName);
    return code;
  }

  static Future<bool> joinRoom({
    required String code,
    required String myName,
  }) async {
    final cleanCode = code.trim().toUpperCase();
    final cleanName = myName.trim();
    if (cleanCode.isEmpty || cleanName.isEmpty) return false;

    final ref = _db.collection(_collection).doc(cleanCode);
    final snap = await ref.get();
    if (!snap.exists) return false;

    await ref.update({'partnerName': cleanName});
    await _saveSession(code: cleanCode, role: 'partner', name: cleanName);
    return true;
  }

  static Future<void> updateMyName({
    required String code,
    required bool asCreator,
    required String newName,
  }) async {
    final clean = newName.trim();
    if (clean.isEmpty) return;
    await _db.collection(_collection).doc(code).update({
      asCreator ? 'creatorName' : 'partnerName': clean,
    });
    await LocalStore.writeSetting('sharedStreakName', clean);
  }

  static Future<void> updatePartnerName({
    required String code,
    required String newPartnerName,
  }) async {
    final clean = newPartnerName.trim();
    if (clean.isEmpty) return;
    await _db.collection(_collection).doc(code).update({
      'partnerName': clean,
    });
  }

  static Future<void> markTodayDone({
    required String code,
    required bool asCreator,
  }) async {
    final ref = _db.collection(_collection).doc(code);
    final today = todayKey();
    final yesterday = yesterdayKey();
    final thisWeek = currentWeekKey();

    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) return;
      final data = snap.data()!;

      final int daysPerWeek = (data['daysPerWeek'] ?? 7) as int;
      final String savedWeek = (data['weekKey'] ?? '') as String;
      int currentStreak = (data['streakCount'] ?? 0) as int;

      final cDays = savedWeek == thisWeek
          ? List<String>.from((data['creatorWeekDays'] as List?) ?? [])
          : <String>[];
      final pDays = savedWeek == thisWeek
          ? List<String>.from((data['partnerWeekDays'] as List?) ?? [])
          : <String>[];

      final myList = asCreator ? cDays : pDays;
      if (!myList.contains(today)) {
        myList.add(today);
      }

      if (daysPerWeek < 7) {
        final alreadyCounted = savedWeek == thisWeek &&
            ((data['creatorWeekDays'] as List?)?.length ?? 0) >= daysPerWeek &&
            ((data['partnerWeekDays'] as List?)?.length ?? 0) >= daysPerWeek;

        if (!alreadyCounted &&
            cDays.length >= daysPerWeek &&
            pDays.length >= daysPerWeek) {
          currentStreak += 1;
        }
      } else {
        final creatorDay = asCreator ? today : data['creatorLastDay'] as String?;
        final partnerDay = asCreator ? data['partnerLastDay'] as String? : today;
        final wasAlreadyDoneToday =
            (asCreator ? data['creatorLastDay'] : data['partnerLastDay']) == today;

        if (!wasAlreadyDoneToday && creatorDay == today && partnerDay == today) {
          final prevCreator = data['creatorLastDay'] as String?;
          final prevPartner = data['partnerLastDay'] as String?;
          final continued = prevCreator == yesterday ||
              prevPartner == yesterday ||
              currentStreak == 0;
          currentStreak = continued ? currentStreak + 1 : 1;
        }
      }

      tx.update(ref, {
        asCreator ? 'creatorLastDay' : 'partnerLastDay': today,
        'weekKey': thisWeek,
        'creatorWeekDays': cDays,
        'partnerWeekDays': pDays,
        'streakCount': currentStreak,
      });
    });
  }

  /// Ayda en fazla 4 Off Day hakkı kullanarak bugünü seri bozulmadan pas geçer.
  static Future<bool> useOffDayToday({
    required String code,
    required bool asCreator,
  }) async {
    final ref = _db.collection(_collection).doc(code);
    final today = todayKey();
    final thisMonth = currentMonthKey();

    bool used = false;
    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) return;
      final data = snap.data()!;

      final String savedMonth = (data['monthKey'] ?? '') as String;
      final cOff = savedMonth == thisMonth
          ? List<String>.from((data['creatorOffDays'] as List?) ?? [])
          : <String>[];
      final pOff = savedMonth == thisMonth
          ? List<String>.from((data['partnerOffDays'] as List?) ?? [])
          : <String>[];

      final myOff = asCreator ? cOff : pOff;
      if (myOff.contains(today)) {
        used = true;
        return;
      }
      if (myOff.length >= SharedStreakData.maxOffDaysPerMonth) {
        used = false;
        return;
      }

      myOff.add(today);
      tx.update(ref, {
        'monthKey': thisMonth,
        'creatorOffDays': cOff,
        'partnerOffDays': pOff,
        asCreator ? 'creatorLastDay' : 'partnerLastDay': today,
      });
      used = true;
    });
    return used;
  }

  static Future<void> addFocusSeconds({
    required String code,
    required bool asCreator,
    required int seconds,
  }) async {
    if (seconds <= 0) return;
    final ref = _db.collection(_collection).doc(code);
    final today = todayKey();

    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) return;
      final data = snap.data()!;
      final savedDay = (data['focusDayKey'] ?? '') as String;

      int cToday = savedDay == today ? ((data['creatorFocusSecondsToday'] ?? 0) as int) : 0;
      int pToday = savedDay == today ? ((data['partnerFocusSecondsToday'] ?? 0) as int) : 0;
      int cTotal = (data['creatorFocusSecondsTotal'] ?? 0) as int;
      int pTotal = (data['partnerFocusSecondsTotal'] ?? 0) as int;

      if (asCreator) {
        cToday += seconds;
        cTotal += seconds;
      } else {
        pToday += seconds;
        pTotal += seconds;
      }

      tx.update(ref, {
        'focusDayKey': today,
        'creatorFocusSecondsToday': cToday,
        'partnerFocusSecondsToday': pToday,
        'creatorFocusSecondsTotal': cTotal,
        'partnerFocusSecondsTotal': pTotal,
      });
    });
  }

  static Future<bool> sendNudge({
    required String code,
    required bool asCreator,
  }) async {
    final ref = _db.collection(_collection).doc(code);
    final snap = await ref.get();
    if (!snap.exists) return false;

    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final lastMs = snap.data()?['lastNudgeMs'] as int?;
    if (lastMs != null && nowMs - lastMs < 5 * 60 * 1000) {
      return false;
    }

    await ref.update({
      'lastNudgeMs': nowMs,
      'lastNudgeBy': asCreator ? 'creator' : 'partner',
    });
    return true;
  }

  static Stream<SharedStreakData?> watchRoom(String code) {
    return _db.collection(_collection).doc(code).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      return SharedStreakData.fromMap(snap.id, snap.data()!);
    }).handleError((e) {
      debugPrint('SharedStreak watch error: $e');
    });
  }
}