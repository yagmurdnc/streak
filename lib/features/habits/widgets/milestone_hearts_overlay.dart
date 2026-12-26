import 'dart:math';
import 'package:flutter/material.dart';

class MilestoneHeartsOverlay {
  /// Sadece bu odada çalışmasını istersen oda kodunu buraya yaz.
  /// Boş bırakırsan tüm ortak serilerde çalışır.
  static const Set<String> onlyRoomCodes = {};

  /// Gün sayısına göre çıkacak özel mesajlar
  static const Map<int, String> messages = {
    7: 'dopdoluuu',
    14: 'nice dolu iki haftalar deyerlimeee',
    30: 'neee beni cok muu seviyosnnn',
    41: 'balmııı cok ozldm',
    42: 'etliekmek',
    50: 'seviglim askmbalm peteyim bebeyim dopdoluu',
    74: 'bartinlandin.',
    100: 'SENİİİİİİİ COKKKKKKKKKKKK SEVİYORMMMMMMM',
    365: '365 gün öncesinden meraba balmmm',
  };

  static bool shouldCelebrate({
    required String roomCode,
    required int streakCount,
    int? lastCelebrated,
  }) {
    if (onlyRoomCodes.isNotEmpty && !onlyRoomCodes.contains(roomCode)) {
      return false;
    }
    if (!messages.containsKey(streakCount)) return false;
    return lastCelebrated != streakCount;
  }

  static Future<void> show(
    BuildContext context, {
    required int streakCount,
    required Color accent,
  }) async {
    final text = messages[streakCount];
    if (text == null) return;

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Kapat',
      barrierColor: Colors.black54,
      transitionDuration: const Duration(milliseconds: 300),
      pageBuilder: (ctx, anim, secAnim) {
        return _HeartsDialog(
          streakCount: streakCount,
          message: text,
          accent: accent,
        );
      },
    );
  }
}

class _HeartsDialog extends StatefulWidget {
  final int streakCount;
  final String message;
  final Color accent;

  const _HeartsDialog({
    required this.streakCount,
    required this.message,
    required this.accent,
  });

  @override
  State<_HeartsDialog> createState() => _HeartsDialogState();
}

class _HeartsDialogState extends State<_HeartsDialog>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_HeartParticle> _hearts;

  @override
  void initState() {
    super.initState();
    final rand = Random();
    _hearts = List.generate(22, (_) {
      return _HeartParticle(
        x: rand.nextDouble(),
        speed: 0.6 + rand.nextDouble() * 0.8,
        size: 16 + rand.nextDouble() * 22,
        drift: (rand.nextDouble() - 0.5) * 0.18,
        delay: rand.nextDouble() * 0.45,
        color: Color.lerp(
              const Color(0xFFE91E63),
              const Color(0xFFF48FB1),
              rand.nextDouble(),
            ) ??
            widget.accent,
      );
    });
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    return Material(
      color: Colors.transparent,
      child: Stack(
        children: [
          AnimatedBuilder(
            animation: _controller,
            builder: (context, _) {
              return Stack(
                children: _hearts.map((h) {
                  final raw = ((_controller.value - h.delay) * h.speed);
                  final progress = raw % 1.0;
                  final y = size.height * (1.05 - progress * 1.15);
                  final x = size.width * (h.x + sin(progress * pi * 2) * h.drift);
                  final opacity = progress < 0.15
                      ? progress / 0.15
                      : (progress > 0.85 ? (1.0 - progress) / 0.15 : 1.0);
                  return Positioned(
                    left: x,
                    top: y,
                    child: Opacity(
                      opacity: opacity.clamp(0.0, 1.0),
                      child: Icon(
                        Icons.favorite_rounded,
                        size: h.size,
                        color: h.color,
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
          Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Card(
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(
                        Icons.favorite_rounded,
                        color: Color(0xFFE91E63),
                        size: 48,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        '${widget.streakCount}. Gün Kutlaması',
                        style: Theme.of(context).textTheme.titleLarge?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 10),
                      Text(
                        widget.message,
                        style: Theme.of(context).textTheme.bodyLarge,
                        textAlign: TextAlign.center,
                      ),
                      const SizedBox(height: 18),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: const Color(0xFFE91E63),
                        ),
                        onPressed: () => Navigator.of(context).pop(),
                        child: const Text('💕 Kapat'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HeartParticle {
  final double x;
  final double speed;
  final double size;
  final double drift;
  final double delay;
  final Color color;

  const _HeartParticle({
    required this.x,
    required this.speed,
    required this.size,
    required this.drift,
    required this.delay,
    required this.color,
  });
}