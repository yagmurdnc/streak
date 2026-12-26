import 'dart:math';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:streak/core/database/local_store.dart';

class SharedStreakData {
  final String code;
  final String title;
  final String creatorName;
  final String? partnerName;
  final int streakCount;
  final String? creatorLastDay;
  final String? partnerLastDay;

  SharedStreakData({
    required this.code,
    required this.title,
    required this.creatorName,
    this.partnerName,
    required this.streakCount,
    this.creatorLastDay,
    this.partnerLastDay,
  });

  factory SharedStreakData.fromMap(String code, Map<String, dynamic> map) {
    return SharedStreakData(
      code: code,
      title: (map['title'] ?? 'Ortak Seri') as String,
      creatorName: (map['creatorName'] ?? 'Ben') as String,
      partnerName: map['partnerName'] as String?,
      streakCount: (map['streakCount'] ?? 0) as int,
      creatorLastDay: map['creatorLastDay'] as String?,
      partnerLastDay: map['partnerLastDay'] as String?,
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
  }) async {
    final code = _generateCode();
    final cleanName = myName.trim();
    await _db.collection(_collection).doc(code).set({
      'title': title.trim(),
      'creatorName': cleanName,
      'partnerName': null,
      'streakCount': 0,
      'creatorLastDay': null,
      'partnerLastDay': null,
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

    await _db.runTransaction((tx) async {
      final snap = await tx.get(ref);
      if (!snap.exists) return;
      final data = snap.data()!;

      final creatorDay = asCreator ? today : data['creatorLastDay'] as String?;
      final partnerDay = asCreator ? data['partnerLastDay'] as String? : today;
      int currentStreak = (data['streakCount'] ?? 0) as int;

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

      tx.update(ref, {
        asCreator ? 'creatorLastDay' : 'partnerLastDay': today,
        'streakCount': currentStreak,
      });
    });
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