import 'package:flutter/material.dart';
import 'package:streak/features/habits/pages/shared_streak_page.dart';
import 'package:streak/services/shared_streak_service.dart';

class SharedStreakBanner extends StatelessWidget {
  const SharedStreakBanner({super.key});

  @override
  Widget build(BuildContext context) {
    final code = SharedStreakService.savedCode;
    final isCreator = SharedStreakService.isCreator;

    if (code == null) {
      return Card(
        margin: EdgeInsets.zero,
        child: ListTile(
          leading: const Icon(Icons.group_add_outlined),
          title: const Text('Ortak Streak'),
          subtitle: const Text('Partnerinle seri başlat veya koda katıl'),
          trailing: const Icon(Icons.chevron_right_rounded),
          onTap: () => Navigator.of(context).push(
            MaterialPageRoute(builder: (_) => const SharedStreakPage()),
          ),
        ),
      );
    }

    final today = SharedStreakService.todayKey();
    final thisMonth = SharedStreakService.currentMonthKey();

    return StreamBuilder<SharedStreakData?>(
      stream: SharedStreakService.watchRoom(code),
      builder: (context, snapshot) {
        final data = snapshot.data;
        if (data == null) {
          return Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.group_outlined),
              title: const Text('Ortak Streak'),
              subtitle: Text('Oda: $code'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const SharedStreakPage()),
              ),
            ),
          );
        }

        final accent = Color(data.colorValue);
        final myDone =
            (isCreator ? data.creatorLastDay : data.partnerLastDay) == today;
        final otherDone =
            (isCreator ? data.partnerLastDay : data.creatorLastDay) == today;
        final myOff = isCreator
            ? data.isCreatorOffToday(today, thisMonth)
            : data.isPartnerOffToday(today, thisMonth);
        final partnerName = isCreator
            ? (data.partnerName ?? 'Partner bekleniyor')
            : data.creatorName;

        final statusText = myOff
            ? 'Bugün Off Day · $partnerName'
            : (myDone && otherDone
                ? 'İkiniz de tamamladınız · $partnerName'
                : (myDone
                    ? 'Sen tamamladın · $partnerName bekleniyor'
                    : '$partnerName: ${otherDone ? "yaptı" : "henüz yapmadı"}'));

        return Card(
          margin: EdgeInsets.zero,
          color: accent.withValues(alpha: 0.12),
          child: ListTile(
            leading: CircleAvatar(
              backgroundColor: accent.withValues(alpha: 0.2),
              child: Text(
                '${data.streakCount}',
                style: TextStyle(
                  color: accent,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            title: Text(
              data.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            subtitle: Text(
              statusText,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            trailing: const Icon(Icons.chevron_right_rounded),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const SharedStreakPage()),
            ),
          ),
        );
      },
    );
  }
}