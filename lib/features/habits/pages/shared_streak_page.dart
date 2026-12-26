import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:streak/features/focus/pages/focus_page.dart';
import 'package:streak/features/habits/pages/habit_form_page.dart';
import 'package:streak/services/notification_service.dart';
import 'package:streak/services/shared_streak_service.dart';

class SharedStreakPage extends StatefulWidget {
  final String? initialCode;
  final bool? initialIsCreator;
  final bool openCreate;

  const SharedStreakPage({
    super.key,
    this.initialCode,
    this.initialIsCreator,
    this.openCreate = false,
  });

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
    _nameController.text = SharedStreakService.savedName;
    if (widget.openCreate) {
      _roomCode = null;
      _isCreator = false;
    } else if (widget.initialCode != null) {
      _roomCode = widget.initialCode;
      _isCreator = widget.initialIsCreator ??
          SharedStreakService.isCreatorFor(widget.initialCode!);
    } else {
      _roomCode = SharedStreakService.savedCode;
      _isCreator = SharedStreakService.isCreator;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _codeController.dispose();
    super.dispose();
  }

  String _fmtDuration(int seconds) {
    final mins = seconds ~/ 60;
    if (mins < 60) return '$mins dk';
    final h = mins ~/ 60;
    final m = mins % 60;
    return m == 0 ? '$h sa' : '$h sa $m dk';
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
        focusMinutes: (picked!['focusMinutes'] ?? 0) as int,
        focusBreakMinutes: (picked!['focusBreakMinutes'] ?? 0) as int,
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

  Future<void> _editRoom(SharedStreakData data) async {
    Map<String, dynamic>? picked;
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => HabitFormPage(
          onSharedSubmit: (formData) => picked = formData,
        ),
      ),
    );
    if (picked == null || !mounted) return;

    setState(() => _busy = true);
    try {
      await SharedStreakService.updateRoom(
        code: data.code,
        title: picked!['title'] as String,
        colorValue: picked!['colorValue'] as int,
        daysPerWeek: picked!['daysPerWeek'] as int,
        scheduleWeekdays: List<int>.from(picked!['scheduleWeekdays'] as List),
        interval: picked!['interval'] as String,
        focusMinutes: (picked!['focusMinutes'] ?? 0) as int,
        focusBreakMinutes: (picked!['focusBreakMinutes'] ?? 0) as int,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ortak alışkanlık güncellendi')),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Güncellenemedi: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _startFocus(SharedStreakData data) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => FocusPage(
          startHabitId: 'shared:${data.code}',
          startMinutes: data.focusMinutes > 0 ? data.focusMinutes : 25,
          breakMinutes:
              data.focusBreakMinutes > 0 ? data.focusBreakMinutes : null,
          startLabel: data.title,
        ),
      ),
    );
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

  Future<void> _useOffDay() async {
    if (_roomCode == null) return;
    setState(() => _busy = true);
    try {
      final ok = await SharedStreakService.useOffDayToday(
        code: _roomCode!,
        asCreator: _isCreator,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            ok
                ? 'Off Day kullanıldı, serin korundu!'
                : 'Bu ayki 4 Off Day hakkın dolmuş.',
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Off Day kullanılamadı: $e')),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _editNameDialog({
    required String title,
    required String initialValue,
    required Future<void> Function(String newName) onSave,
  }) async {
    final controller = TextEditingController(text: initialValue);
    final result = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(title),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Yeni isim',
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('İptal'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(ctx).pop(controller.text.trim()),
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
    controller.dispose();
    if (result == null || result.isEmpty || !mounted) return;
    await onSave(result);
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
    final current = _roomCode;
    await SharedStreakService.leaveRoom(current);
    if (!mounted) return;
    Navigator.of(context).pop();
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
              tooltip: 'Bu odadan çık',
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
                  'Alışkanlık adını, rengini, ikonunu, günlerini ve Pomodoro süresini uygulamanın kendi formundan seçebilirsin.',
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
    final thisMonth = SharedStreakService.currentMonthKey();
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
                    child: const Text('Listeden kaldır ve geri dön'),
                  ),
                ],
              ),
            ),
          );
        }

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
              NotificationService().showFocusEnd(
                title: data.title,
                body: '👋 $sender seni dürttü! Ortak seriyi unutma.',
              );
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
        final myOffToday = _isCreator
            ? data.isCreatorOffToday(today, thisMonth)
            : data.isPartnerOffToday(today, thisMonth);
        final otherOffToday = _isCreator
            ? data.isPartnerOffToday(today, thisMonth)
            : data.isCreatorOffToday(today, thisMonth);
        final myOffLeft = _isCreator
            ? data.creatorOffDaysLeft(thisMonth)
            : data.partnerOffDaysLeft(thisMonth);
        final myTodaySec = _isCreator
            ? data.creatorTodaySec(today)
            : data.partnerTodaySec(today);
        final otherTodaySec = _isCreator
            ? data.partnerTodaySec(today)
            : data.creatorTodaySec(today);
        final myTotalSec = _isCreator
            ? data.creatorFocusSecondsTotal
            : data.partnerFocusSecondsTotal;
        final otherTotalSec = _isCreator
            ? data.partnerFocusSecondsTotal
            : data.creatorFocusSecondsTotal;

        final otherName = _isCreator
            ? (data.partnerName ?? 'Partner bekleniyor...')
            : data.creatorName;
        final myName =
            _isCreator ? data.creatorName : (data.partnerName ?? 'Sen');

        final hasWeekdays = data.scheduleWeekdays.isNotEmpty;
        final isRestDay =
            hasWeekdays && !data.scheduleWeekdays.contains(todayWeekday);
        final scheduleLabel = hasWeekdays
            ? data.scheduleWeekdays.map((d) => _dayNames[d] ?? '').join(' · ')
            : (data.daysPerWeek < 7
                ? 'Haftada ${data.daysPerWeek} gün'
                : 'Her gün');

        final pomodoroLabel = data.focusMinutes > 0
            ? (data.focusBreakMinutes > 0
                ? 'Pomodoro: ${data.focusMinutes} dk / ${data.focusBreakMinutes} dk mola'
                : 'Odak: ${data.focusMinutes} dk')
            : 'Odak / Pomodoro Başlat';

        return ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Card(
              color: accent.withValues(alpha: 0.12),
              child: Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Flexible(
                          child: Text(
                            data.title,
                            style: Theme.of(context).textTheme.headlineSmall,
                            textAlign: TextAlign.center,
                          ),
                        ),
                        IconButton(
                          tooltip: 'Alışkanlığı düzenle',
                          icon: const Icon(Icons.edit_outlined, size: 20),
                          onPressed: _busy ? null : () => _editRoom(data),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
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
                    const SizedBox(height: 12),
                    FilledButton.tonalIcon(
                      onPressed: () => _startFocus(data),
                      icon: const Icon(Icons.play_arrow_rounded),
                      label: Text(pomodoroLabel),
                    ),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      alignment: WrapAlignment.center,
                      children: [
                        OutlinedButton.icon(
                          onPressed: _busy ? null : () => _editRoom(data),
                          icon: const Icon(Icons.edit_outlined, size: 16),
                          label: const Text('Düzenle'),
                        ),
                        ActionChip(
                          avatar: const Icon(Icons.copy_rounded, size: 16),
                          label: Text('Kod: ${data.code}'),
                          onPressed: () {
                            Clipboard.setData(ClipboardData(text: data.code));
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Davet kodu kopyalandı'),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            _StatusTile(
              name: '$myName (Sen)',
              done: myDone,
              offDay: myOffToday,
              focusText:
                  'Bugün: ${_fmtDuration(myTodaySec)} · Toplam: ${_fmtDuration(myTotalSec)}',
              onEdit: () => _editNameDialog(
                title: 'Kendi İsmini Düzenle',
                initialValue: myName,
                onSave: (val) => SharedStreakService.updateMyName(
                  code: data.code,
                  asCreator: _isCreator,
                  newName: val,
                ),
              ),
            ),
            _StatusTile(
              name: otherName,
              done: otherDone,
              offDay: otherOffToday,
              focusText:
                  'Bugün: ${_fmtDuration(otherTodaySec)} · Toplam: ${_fmtDuration(otherTotalSec)}',
              onEdit: data.partnerName == null && _isCreator
                  ? () => _editNameDialog(
                        title: 'Partner İsmi Belirle',
                        initialValue: '',
                        onSave: (val) => SharedStreakService.updatePartnerName(
                          code: data.code,
                          newPartnerName: val,
                        ),
                      )
                  : () => _editNameDialog(
                        title: 'Partner İsmini Değiştir',
                        initialValue: otherName,
                        onSave: (val) => _isCreator
                            ? SharedStreakService.updatePartnerName(
                                code: data.code,
                                newPartnerName: val,
                              )
                            : SharedStreakService.updateMyName(
                                code: data.code,
                                asCreator: true,
                                newName: val,
                              ),
                      ),
            ),
            const SizedBox(height: 20),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: (myDone || isRestDay) ? Colors.grey : accent,
              ),
              onPressed: (myDone || isRestDay || _busy) ? null : _markDone,
              icon: Icon(myDone
                  ? Icons.check_circle
                  : (isRestDay
                      ? Icons.hotel_rounded
                      : Icons.local_fire_department)),
              label: Text(
                myOffToday
                    ? 'Bugün Off Day Kullanıldı'
                    : (myDone
                        ? 'Bugün Tamamlandı'
                        : (isRestDay
                            ? 'Bugün Dinlenme Günü'
                            : 'Bugünü Tamamla')),
              ),
            ),
            if (!myDone && !isRestDay) ...[
              const SizedBox(height: 10),
              OutlinedButton.icon(
                onPressed: (_busy || myOffLeft <= 0) ? null : _useOffDay,
                icon: const Icon(Icons.beach_access_outlined),
                label: Text('Off Day Kullan (Kalan hak: $myOffLeft/4)'),
              ),
            ],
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
  final bool offDay;
  final String? focusText;
  final VoidCallback? onEdit;

  const _StatusTile({
    required this.name,
    required this.done,
    this.offDay = false,
    this.focusText,
    this.onEdit,
  });

  @override
  Widget build(BuildContext context) {
    final icon = offDay
        ? Icons.beach_access_rounded
        : (done ? Icons.check_circle_rounded : Icons.hourglass_bottom_rounded);
    final color =
        offDay ? Colors.blue : (done ? Colors.green : Colors.orange);
    final baseSub = offDay
        ? 'Bugün Off Day kullandı'
        : (done ? 'Bugün yaptı' : 'Bugün henüz yapmadı');
    final subtitle = focusText == null ? baseSub : '$baseSub\n$focusText';

    return Card(
      child: ListTile(
        leading: Icon(icon, color: color),
        title: Text(name),
        subtitle: Text(subtitle),
        isThreeLine: focusText != null,
        trailing: onEdit == null
            ? null
            : IconButton(
                tooltip: 'İsmi değiştir',
                icon: const Icon(Icons.edit_outlined, size: 20),
                onPressed: onEdit,
              ),
      ),
    );
  }
}