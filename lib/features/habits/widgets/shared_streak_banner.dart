import 'package:flutter/material.dart';
import 'package:streak/features/habits/pages/shared_streak_page.dart';
import 'package:streak/services/shared_streak_service.dart';

class SharedStreakBanner extends StatefulWidget {
  const SharedStreakBanner({super.key});

  @override
  State<SharedStreakBanner> createState() => _SharedStreakBannerState();
}

class _SharedStreakBannerState extends State<SharedStreakBanner> {
  Future<void> _openCreate() async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => const SharedStreakPage(openCreate: true),
      ),
    );
    if (mounted) setState(() {});
  }

  Future<void> _openRoom(SharedStreakMembership room) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SharedStreakPage(
          initialCode: room.code,
          initialIsCreator: room.isCreator,
        ),
      ),
    );
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final rooms = SharedStreakService.savedRooms;
    final today = SharedStreakService.todayKey();
    final thisMonth = SharedStreakService.currentMonthKey();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      mainAxisSize: MainAxisSize.min,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Row(
            children: [
              const Icon(Icons.group_rounded, size: 18),
              const SizedBox(width: 6),
              Text(
                'Ortak Streakler',
                style: Theme.of(context).textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
              ),
              const Spacer(),
              TextButton.icon(
                onPressed: _openCreate,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Ekle'),
                style: TextButton.styleFrom(
                  visualDensity: VisualDensity.compact,
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                ),
              ),
            ],
          ),
        ),
        if (rooms.isEmpty)
          Card(
            margin: EdgeInsets.zero,
            child: ListTile(
              leading: const Icon(Icons.group_add_outlined),
              title: const Text('Henüz ortak streak yok'),
              subtitle: const Text('Partnerinle seri başlat veya koda katıl'),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: _openCreate,
            ),
          )
        else
          ...rooms.map(
            (room) => Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: StreamBuilder<SharedStreakData?>(
                stream: SharedStreakService.watchRoom(room.code),
                builder: (context, snapshot) {
                  final data = snapshot.data;
                  if (data == null) {
                    return Card(
                      margin: EdgeInsets.zero,
                      child: ListTile(
                        leading: const Icon(Icons.group_outlined),
                        title: const Text('Ortak Streak'),
                        subtitle: Text('Oda: ${room.code}'),
                        trailing: const Icon(Icons.chevron_right_rounded),
                        onTap: () => _openRoom(room),
                      ),
                    );
                  }

                  final accent = Color(data.colorValue);
                  final myDone = (room.isCreator
                          ? data.creatorLastDay
                          : data.partnerLastDay) ==
                      today;
                  final otherDone = (room.isCreator
                          ? data.partnerLastDay
                          : data.creatorLastDay) ==
                      today;
                  final myOff = room.isCreator
                      ? data.isCreatorOffToday(today, thisMonth)
                      : data.isPartnerOffToday(today, thisMonth);
                  final partnerName = room.isCreator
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
                      onTap: () => _openRoom(room),
                    ),
                  );
                },
              ),
            ),
          ),
      ],
    );
  }
}