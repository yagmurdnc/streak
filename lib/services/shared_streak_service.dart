@'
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
  final String creatorName;
  final String? partnerName;
  final int streakCount;
  final String? creatorLastDay;
  final String? partnerLastDay;
  final List<String> creatorWeekDays;
  final List<String> partnerWeekDays;
  final String weekKey;
  final int? lastNudgeMs;
  final String? lastNudgeBy;

  SharedStreakData({
    required this.code,
    required this.title,
    required this.emoji,
    required this.colorValue,
    required this.daysPerWeek,
    required this.creatorName,
    this.partnerName,
    required this.streakCount,
    this.creatorLastDay,
    this.partnerLastDay,
    required this.creatorWeekDays,
    required this.partnerWeekDays,
    required this.weekKey,
    this.lastNudgeMs,
    this.lastNudgeBy,
  });

  bool isCreatorDoneToday(String today) => creatorLastDay == today;
  bool isPartnerDoneToday(String today) => partnerLastDay == today;

  int creatorCountThisWeek(String currentWeek) =>
      weekKey == currentWeek ? creatorWeekDays.length : 0;

  int partnerCountThisWeek(String currentWeek) =>
      weekKey == currentWeek ? partnerWeekDays.length : 0;

  factory SharedStreakData.fromMap(String code, Map<String, dynamic> map) {
    final cDays = (map['creatorWeekDays'] as List?)?.cast<String>() ?? [];
    final pDays = (map['partnerWeekDays'] as List?)?.cast<String>() ?? [];
    return SharedStreakData(
      code: code,
      title: (map['title'] ?? 'Ortak Seri') as String,
      emoji: (map['emoji'] ?? '🔥') as String,
      colorValue: (map['colorValue'] ?? 0xFFE91E63) as int,
      daysPerWeek: (map['daysPerWeek'] ?? 7) as int,
      creatorName: (map['creatorName'] ?? 'Ben') as String,
      partnerName: map['partnerName'] as String?,
      streakCount: (map['streakCount'] ?? 0) as int,
      creatorLastDay: map['creatorLastDay'] as String?,
      partnerLastDay: map['partnerLastDay'] as String?,
      creatorWeekDays: cDays,
      partnerWeekDays: pDays,
      weekKey: (map['weekKey'] ?? '') as String,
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

  /// Pazartesi bazlı hafta anahtarı (ör: 2026-12-21)
  static String currentWeekKey([DateTime? date]) {
    final d = date ?? DateTime.now();
    final monday = d.subtract(Duration(days: d.weekday - 1));
    return todayKey(monday);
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
    int daysPerWeek = 3,
  }) async {
    final code = _generateCode();
    final cleanName = myName.trim();
    await _db.collection(_collection).doc(code).set({
      'title': title.trim(),
      'emoji': emoji,
      'colorValue': colorValue,
      'daysPerWeek': daysPerWeek.clamp(1, 7),
      'creatorName': cleanName,
      'partnerName': null,
      'streakCount': 0,
      'creatorLastDay': null,
      'partnerLastDay': null,
      'weekKey': currentWeekKey(),
      'creatorWeekDays': <String>[],
      'partnerWeekDays': <String>[],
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
        // Esnek haftalık hedef: ikisi de bu hafta hedef gün sayısına ulaştıysa seri artar
        final alreadyCounted = (asCreator
                ? (savedWeek == thisWeek &&
                    ((data['creatorWeekDays'] as List?)?.length ?? 0) >= daysPerWeek &&
                    ((data['partnerWeekDays'] as List?)?.length ?? 0) >= daysPerWeek)
                : (savedWeek == thisWeek &&
                    ((data['creatorWeekDays'] as List?)?.length ?? 0) >= daysPerWeek &&
                    ((data['partnerWeekDays'] as List?)?.length ?? 0) >= daysPerWeek));

        if (!alreadyCounted &&
            cDays.length >= daysPerWeek &&
            pDays.length >= daysPerWeek) {
          currentStreak += 1;
        }
      } else {
        // Her gün hedefi
        final creatorDay = asCreator ? today : data['creatorLastDay'] as String?;
        final partnerDay = asCreator ? data['partnerLastDay'] as String? : today;
        final wasAlreadyDoneToday =
            (asCreator ? data['creatorLastDay'] : data['partnerLastDay']) == today;

        if (!wasAlreadyDoneToday && creatorDay == today && partnerDay == today) {
          final prevCreator = data['creatorLastDay'] as String?;
          final prevPartner = data['partnerLastDay'] as String?;
          final continued = (prevCreator == yesterday ||
              prevPartner == yesterday ||
              currentStreak == 0);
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

  /// Karşı tarafa dürtme (nudge) gönderir. 5 dk içinde spam yapılmasını engeller.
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
      return false; // 5 dakika bekleme süresi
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