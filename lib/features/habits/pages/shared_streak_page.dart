import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:streak/services/shared_streak_service.dart';
import 'package:streak/features/habits/pages/habit_form_page.dart';

class SharedStreakPage extends StatefulWidget {
  const SharedStreakPage({super.key});

  @override
  State<SharedStreakPage> createState() => _SharedStreakPageState();
}

class _SharedStreakPageState extends State<SharedStreakPage> {
  final _nameController = TextEditingController();
  final _codeController = TextEditingController();

  String? _roomCode;
  bool _isCreator = false;
  bool _busy = false;
  String? _error;
  int? _lastSeenNudgeMs;

  static const _dayNames = {
    1: 'Pzt',
    2: 'Sal',
    3: 'Çar',
    4: 'Per',
    5: 'Cum',
    6: 'Cmt',
    7: 'Paz',
  };

  @override
  void initState() {
    super.initState();
    _roomCode = SharedStreakService.savedCode;
    _isCreator = SharedStreakService.isCreator;
    _nameController.text = SharedStreakService.savedName;
  }

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  Future<void> _createRoom() async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Önce ismini yaz.');
      return;
    }

    Map<String, dynamic>? picked;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HabitFormPage(
          onSharedSubmit: (data) => picked = data,
        ),
      ),
    );
    if (picked == null || !mounted) return;

    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final code = await SharedStreakService.createRoom(
        title: picked!['title'] as String,
        myName: name,
        emoji: '🔥',
        colorValue: picked!['colorValue'] as int,
        daysPerWeek: picked!['daysPerWeek'] as int,
        scheduleWeekdays: List<int>.from(picked!['scheduleWeekdays'] as List),
        interval: picked!['interval'] as String,
      );
      if (!mounted) return;
      setState(() {
        _roomCode = code;
        _isCreator = true;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Oda oluşturulamadı: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _joinRoom() async {
    final name = _nameController.text.trim();
    final code = _codeController.text.trim().toUpperCase();
    if (name.isEmpty || code.length < 4) {
      setState(() => _error = 'İsmini ve geçerli bir davet kodunu yaz.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final ok = await SharedStreakService.joinRoom(code: code, myName: name);
      if (!mounted) return;
      if (!ok) {
        setState(() => _error = 'Bu koda ait bir ortak seri bulunamadı.');
      } else {
        setState(() {
          _roomCode = code;
          _isCreator = false;
        });
      }
    } catch (e) {
      if (!mounted) return;
      setState(() => _error = 'Odaya katılınamadı: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _markDone() async {
    if (_roomCode == null) return;
    setState(() => _busy = true);
    try {
      await SharedStreakService.markTodayDone(
        code: _roomCode!,
        asCreator: _isCreator,
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Kaydedilemedi: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _sendNudge() async {
    if (_roomCode == null) return;
    setState(() => _busy = true);
    try {
      final sent = await SharedStreakService.sendNudge(
        code: _roomCode!,
        asCreator: _isCreator,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            sent
                ? 'Dürtme gönderildi!'
                : 'Biraz bekle, 5 dakikada bir dürtebilirsin.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Dürtme gönderilemedi: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _leave() async {
    await SharedStreakService.leaveRoom();
    if (!mounted) return;
    setState(() {
      _roomCode = null;
      _isCreator = false;
      _error = null;
      _lastSeenNudgeMs = null;
    });
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Scaffold(
      appBar: AppBar(
        title: const Text('Ortak Streak'),
        actions: [
          if (_roomCode != null)
            IconButton(
              tooltip: 'Odadan çık',
              icon: const Icon(Icons.logout_rounded),
              onPressed: _leave,
            ),
        ],
      ),
      body: _roomCode == null
          ? _buildSetup(scheme)
          : _buildLiveRoom(_roomCode!, scheme),
    );
  }

  Widget _buildSetup(ColorScheme scheme) {
    return ListView(
      padding: const EdgeInsets.all(20),
      children: [
        TextField(
          controller: _nameController,
          decoration: const InputDecoration(
            labelText: 'Senin ismin',
            border: OutlineInputBorder(),
          ),
        ),
        const SizedBox(height: 20),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Yeni Ortak Seri Başlat',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                const Text(
                  'Alışkanlık adını, rengini, ikonunu ve günlerini (ör. Pzt-Çar-Cum) uygulamanın kendi formundan seçebilirsin.',
                ),
                const SizedBox(height: 12),
                FilledButton.icon(
                  onPressed: _busy ? null : _createRoom,
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Alışkanlık Oluştur & Oda Kur'),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  'Davet Koduyla Katıl',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _codeController,
                  textCapitalization: TextCapitalization.characters,
                  decoration: const InputDecoration(
                    labelText: '6 haneli kod',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                OutlinedButton(
                  onPressed: _busy ? null : _joinRoom,
                  child: const Text('Odaya Katıl'),
                ),
              ],
            ),
          ),
        ),
        if (_error != null) ...[
          const SizedBox(height: 16),
          Text(
            _error!,
            style: TextStyle(color: scheme.error),
            textAlign: TextAlign.center,
          ),
        ],
      ],
    );
  }

  Widget _buildLiveRoom(String code, ColorScheme scheme) {
    final today = SharedStreakService.todayKey();
    final todayWeekday = DateTime.now().weekday;

    return StreamBuilder<SharedStreakData?>(
      stream: SharedStreakService.watchRoom(code),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(child: CircularProgressIndicator());
        }
        final data = snapshot.data;
        if (data == null) {
          return Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Text('Oda bulunamadı veya silindi.'),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _leave,
                    child: const Text('Geri dön'),
                  ),
                ],
              ),
            ),
          );
        }

        // Karşı taraftan yeni dürtme geldiyse uyarı göster
        final myRole = _isCreator ? 'creator' : 'partner';
        if (data.lastNudgeMs != null &&
            data.lastNudgeBy != null &&
            data.lastNudgeBy != myRole &&
            _lastSeenNudgeMs != data.lastNudgeMs) {
          final isFirstLoad = _lastSeenNudgeMs == null;
          _lastSeenNudgeMs = data.lastNudgeMs;
          if (!isFirstLoad) {
            final sender = data.lastNudgeBy == 'creator'
                ? data.creatorName
                : (data.partnerName ?? 'Partnerin');
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (!mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Text('👋 $sender seni dürttü! Ortak seriyi unutma.'),
                ),
              );
            });
          }
        }

        final accent = Color(data.colorValue);
        final myDone =
            (_isCreator ? data.creatorLastDay : data.partnerLastDay) == today;
        final otherDone =
            (_isCreator ? data.partnerLastDay : data.creatorLastDay) == today;
        final otherName = _isCreator
            ? (data.partnerName ?? 'Partner bekleniyor...')
            : data.creatorName;

        final hasWeekdays = data.scheduleWeekdays.isNotEmpty;
        final isRestDay =
            hasWeekdays && !data.scheduleWeekdays.contains(todayWeekday);
        final scheduleLabel = hasWeekdays
            ? data.scheduleWeekdays.map((d) => _dayNames[d] ?? '').join(' · ')
            : (data.daysPerWeek < 7
                ? 'Haftada ${data.daysPerWeek} gün'
                : 'Her gün');

        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Card(
              color: accent.withValues(alpha: 0.12),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Text(
                      data.title,
                      style: Theme.of(context).textTheme.headlineSmall,
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '${data.streakCount}',
                      style:
                          Theme.of(context).textTheme.displayMedium?.copyWith(
                                color: accent,
                                fontWeight: FontWeight.bold,
                              ),
                    ),
                    Text(data.daysPerWeek < 7
                        ? 'Ortak Haftalık Seri'
                        : 'Ortak Gün Serisi'),
                    const SizedBox(height: 6),
                    Text(
                      scheduleLabel,
                      style: TextStyle(
                        color: accent,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 16),
                    InkWell(
                      onTap: () {
                        Clipboard.setData(ClipboardData(text: data.code));
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('Davet kodu kopyalandı')),
                        );
                      },
                      child: Chip(
                        avatar: const Icon(Icons.copy_rounded, size: 18),
                        label: Text('Kod: ${data.code}'),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            _StatusTile(
              name: _isCreator
                  ? '${data.creatorName} (Sen)'
                  : '${data.partnerName ?? 'Sen'} (Sen)',
              done: myDone,
            ),
            _StatusTile(
              name: otherName,
              done: otherDone,
            ),
            const SizedBox(height: 24),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: (myDone || isRestDay) ? Colors.grey : accent,
              ),
              onPressed: (myDone || isRestDay || _busy) ? null : _markDone,
              icon: Icon(myDone
                  ? Icons.check_circle
                  : (isRestDay ? Icons.hotel_rounded : Icons.local_fire_department)),
              label: Text(
                myDone
                    ? 'Bugün Tamamlandı'
                    : (isRestDay ? 'Bugün Dinlenme Günü' : 'Bugünü Tamamla'),
              ),
            ),
            if (data.partnerName != null && !otherDone && !isRestDay) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: _busy ? null : _sendNudge,
                icon: const Icon(Icons.notifications_active_outlined),
                label: const Text('Partneri Dürt'),
              ),
            ],
          ],
        );
      },
    );
  }
}

class _StatusTile extends StatelessWidget {
  final String name;
  final bool done;

  const _StatusTile({required this.name, required this.done});

  @override
  Widget build(BuildContext context) {
    return Card(
      child: ListTile(
        leading: Icon(
          done ? Icons.check_circle_rounded : Icons.hourglass_bottom_rounded,
          color: done ? Colors.green : Colors.orange,
        ),
        title: Text(name),
        subtitle: Text(done ? 'Bugün yaptı' : 'Bugün henüz yapmadı'),
      ),
    );
  }
}
