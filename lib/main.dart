import 'dart:async';

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'agenda_query.dart';
import 'agenda_store.dart';
import 'entry_dialog.dart';
import 'phone_calendar.dart';
import 'reminder_service.dart';

void main() => runApp(const GunlukApp());

class GunlukApp extends StatelessWidget {
  const GunlukApp({super.key});

  @override
  Widget build(BuildContext context) {
    const ink = Color(0xFF20221F);
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Günlük',
      locale: const Locale('tr'),
      supportedLocales: const [Locale('tr')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      theme: ThemeData(
        scaffoldBackgroundColor: const Color(0xFFF7F6F2),
        colorScheme: ColorScheme.fromSeed(seedColor: const Color(0xFF526F58)),
        textTheme: const TextTheme(
          headlineMedium: TextStyle(
            fontSize: 32,
            fontWeight: FontWeight.w700,
            color: ink,
          ),
          titleLarge: TextStyle(fontWeight: FontWeight.w700, color: ink),
        ),
      ),
      home: const TodayPage(),
    );
  }
}

class TodayPage extends StatefulWidget {
  const TodayPage({super.key});

  @override
  State<TodayPage> createState() => _TodayPageState();
}

class _TodayPageState extends State<TodayPage> with WidgetsBindingObserver {
  final _store = AgendaStore();
  final _reminders = ReminderService();
  final _agendaSearch = TextEditingController();
  AgendaFilter _agendaFilter = AgendaFilter.all;
  List<AgendaItem> _items = [];
  List<Habit> _habits = [];
  DateTime _today = DateUtils.dateOnly(DateTime.now());
  Timer? _dayTimer;
  int _tab = 0;
  bool _loading = true;
  bool _writing = false;
  bool _loadFailed = false;
  ReminderStatus _reminderStatus = ReminderStatus.ready;
  bool _requestedReminderPermission = false;
  bool _changingReminderSettings = false;
  bool _openingCalendar = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _updateDay();
    unawaited(_load());
  }

  @override
  void dispose() {
    _dayTimer?.cancel();
    _agendaSearch.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state != AppLifecycleState.resumed) return;
    _updateDay();
    if (!_loading && !_writing && !_loadFailed) {
      unawaited(_refreshReminders());
    }
  }

  void _updateDay() {
    final now = DateTime.now();
    final today = DateUtils.dateOnly(now);
    if (today != _today) setState(() => _today = today);
    final tomorrow = DateTime(today.year, today.month, today.day + 1);
    _dayTimer?.cancel();
    _dayTimer = Timer(tomorrow.difference(now), _updateDay);
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final items = await _store.readItems();
      final habits = await _store.readHabits();
      if (!mounted) return;
      setState(() {
        _items = items;
        _habits = habits;
        _loadFailed = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loadFailed = true);
    } finally {
      if (mounted) setState(() => _loading = false);
    }
    if (mounted && !_loadFailed) await _refreshReminders();
  }

  Future<void> _refreshReminders({bool requestPermission = false}) async {
    final status = await _reminders.sync(
      _items,
      requestPermission: requestPermission,
    );
    if (mounted) setState(() => _reminderStatus = status);
  }

  Future<void> _changeReminderSettings() async {
    if (_changingReminderSettings) return;
    setState(() => _changingReminderSettings = true);
    try {
      if (_reminderStatus == ReminderStatus.permissionRequired) {
        if (!_requestedReminderPermission) {
          _requestedReminderPermission = true;
          await _refreshReminders(requestPermission: true);
        } else if (!await _reminders.openSettings() && mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Telefon ayarlarından Günlük bildirimlerini aç.'),
            ),
          );
        }
      } else {
        await _refreshReminders();
      }
    } finally {
      if (mounted) setState(() => _changingReminderSettings = false);
    }
  }

  Future<bool> _write(Future<void> Function() action) async {
    if (_writing || _loading || _loadFailed) return false;
    setState(() => _writing = true);
    try {
      await action();
      if (mounted) await _load();
      return true;
    } catch (_) {
      return false;
    } finally {
      if (mounted) setState(() => _writing = false);
    }
  }

  Future<void> _change(
    Future<void> Function() action, {
    String? successMessage,
    SnackBarAction? successAction,
  }) async {
    final saved = await _write(action);
    if (!mounted) return;
    final message = saved
        ? successMessage
        : 'Değişiklik kaydedilemedi. Tekrar dene.';
    if (message != null) {
      final messenger = ScaffoldMessenger.of(context);
      messenger.hideCurrentSnackBar();
      messenger.showSnackBar(
        SnackBar(content: Text(message), action: saved ? successAction : null),
      );
    }
  }

  Future<void> _postpone(AgendaItem item, DateTime newDate) {
    final dateLabel = MaterialLocalizations.of(context)
        .formatMediumDate(newDate);
    return _change(
      () => _store.saveItem(item.onDate(newDate)),
      successMessage: 'Kayıt $dateLabel tarihine taşındı.',
      successAction: _tab == 0
          ? SnackBarAction(label: 'Ajandayı aç', onPressed: _showFullAgenda)
          : null,
    );
  }

  void _showFullAgenda() {
    setState(() {
      _agendaSearch.clear();
      _agendaFilter = AgendaFilter.all;
      _tab = 1;
    });
  }

  Future<void> _openCalendar(AgendaItem item) async {
    if (_openingCalendar) return;
    setState(() => _openingCalendar = true);
    try {
      await openCalendarEditor(item);
    } on PlatformException catch (error) {
      if (mounted) {
        final message = switch (error.code) {
          'calendar_unavailable' =>
            'Bu cihazda bir takvim düzenleyicisi açılamadı.',
          'calendar_permission' =>
            'Takvim erişimini telefon ayarlarından açabilirsin.',
          _ => 'Takvim açılamadı. Tekrar dene.',
        };
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(message)));
      }
    } on MissingPluginException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Bu cihazda takvim düzenleyicisi yok.')),
        );
      }
    } finally {
      if (mounted) setState(() => _openingCalendar = false);
    }
  }

  Future<void> _editItem([AgendaItem? item]) => showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => EntryDialog(
      title: item == null ? 'Aklındakini ekle' : 'Kaydı düzenle',
      initialTitle: item?.title ?? '',
      initialDate: item?.date ?? DateUtils.dateOnly(DateTime.now()),
      initialMinute: item?.minuteOfDay,
      onSave: (title, date, minute) async {
        final saved = await _write(
          () => _store.saveItem(
            AgendaItem(
              id: item?.id,
              title: title,
              date: date!,
              minuteOfDay: minute,
              done: item?.done ?? false,
            ),
          ),
        );
        if (saved && mounted) {
          final showInAgenda = _tab == 0 && !DateUtils.isSameDay(date, _today);
          if (showInAgenda || (_tab == 1 && item == null)) _showFullAgenda();
        }
        return saved;
      },
    ),
  );

  Future<void> _addHabit() => showDialog<void>(
    context: context,
    barrierDismissible: false,
    builder: (context) => EntryDialog(
      title: 'Alışkanlık ekle',
      onSave: (title, _, _) => _write(() => _store.addHabit(title)),
    ),
  );

  Future<void> _confirmDelete(Future<void> Function() action) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Kayıt silinsin mi?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Vazgeç'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Sil'),
          ),
        ],
      ),
    );
    if (confirmed == true && mounted) await _change(action);
  }

  void _setHabit(Habit habit, bool done) {
    final day = done ? dayKey(DateTime.now()) : null;
    unawaited(_change(() => _store.setHabitDone(habit.id, day)));
  }

  @override
  Widget build(BuildContext context) {
    final material = MaterialLocalizations.of(context);
    final todayItems = _items
        .where((item) => DateUtils.isSameDay(item.date, _today))
        .toList();
    final earlierItems = _tab == 0
        ? pendingBefore(_items, _today)
        : <AgendaItem>[];
    final reminderNotice = _reminderNotice();

    return Scaffold(
      body: SafeArea(
        bottom: false,
        child: KeyedSubtree(
          key: ValueKey(_tab),
          child: ListView(
            padding: const EdgeInsets.fromLTRB(22, 16, 22, 102),
            children: [
              const _Brand(),
              const SizedBox(height: 28),
              if (_tab == 0) ...[
                Text(
                  material.formatFullDate(_today),
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
                const SizedBox(height: 4),
              ],
              Text(
                ['Bugün', 'Ajanda', 'Alışkanlıklar'][_tab],
                style: Theme.of(context).textTheme.headlineMedium,
              ),
              const SizedBox(height: 20),
              if (_tab != 2 && !_loadFailed && reminderNotice != null) ...[
                reminderNotice,
                const SizedBox(height: 16),
              ],
              if (_loadFailed) ...[
                const Text('Kayıtlar açılırken bir sorun oluştu.'),
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton(
                    onPressed: _loading ? null : _load,
                    child: const Text('Tekrar dene'),
                  ),
                ),
              ] else if (_loading && !_writing)
                const Center(child: CircularProgressIndicator())
              else if (_tab == 0) ...[
                if (todayItems.isEmpty)
                  const _EmptyCard('Bugün için kayıt yok.')
                else
                  for (final item in todayItems) _agendaTile(item),
                if (earlierItems.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  ExpansionTile(
                    title: const Text('Önceki günlerden'),
                    subtitle: Text('${earlierItems.length} bekleyen kayıt'),
                    shape: const Border(),
                    collapsedShape: const Border(),
                    children: [
                      for (final item in earlierItems)
                        _agendaTile(item, showDate: true),
                    ],
                  ),
                ],
                const SizedBox(height: 24),
                Text(
                  'Alışkanlıklar',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                const SizedBox(height: 8),
                if (_habits.isEmpty)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                      onPressed: _writing ? null : _addHabit,
                      icon: const Icon(Icons.add_rounded),
                      label: const Text('Alışkanlık ekle'),
                    ),
                  )
                else
                  for (final habit in _habits) _habitTile(habit),
              ] else if (_tab == 1)
                ..._agendaContents(material)
              else ...[
                if (_habits.isEmpty)
                  const _EmptyCard('Henüz bir alışkanlık eklemedin.'),
                for (final habit in _habits) _habitTile(habit, canDelete: true),
              ],
            ],
          ),
        ),
      ),
      floatingActionButton: _loading || _loadFailed || _writing
          ? null
          : FloatingActionButton.extended(
              onPressed: _tab == 2 ? _addHabit : () => _editItem(),
              backgroundColor: const Color(0xFF526F58),
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: Text(_tab == 2 ? 'Alışkanlık ekle' : 'Aklındakini ekle'),
            ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: (index) => setState(() => _tab = index),
        backgroundColor: const Color(0xFFFFFEFC),
        indicatorColor: const Color(0xFFE7EADF),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.today_outlined),
            selectedIcon: Icon(Icons.today_rounded),
            label: 'Bugün',
          ),
          NavigationDestination(
            icon: Icon(Icons.calendar_month_outlined),
            selectedIcon: Icon(Icons.calendar_month_rounded),
            label: 'Ajanda',
          ),
          NavigationDestination(
            icon: Icon(Icons.repeat_rounded),
            label: 'Alışkanlıklar',
          ),
        ],
      ),
    );
  }

  List<Widget> _agendaContents(MaterialLocalizations material) {
    final filtered = findAgendaItems(_items, _agendaSearch.text, _agendaFilter);
    final days = <DateTime, List<AgendaItem>>{};
    for (final item in filtered) {
      (days[item.date] ??= []).add(item);
    }
    const labels = {
      AgendaFilter.all: 'Tümü',
      AgendaFilter.pending: 'Bekleyen',
      AgendaFilter.completed: 'Tamamlanan',
    };
    return [
      TextField(
        key: const ValueKey('agenda-search'),
        controller: _agendaSearch,
        onChanged: (_) => setState(() {}),
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          labelText: 'Ajandada ara',
          prefixIcon: const Icon(Icons.search_rounded),
          suffixIcon: _agendaSearch.text.isEmpty
              ? null
              : IconButton(
                  tooltip: 'Aramayı temizle',
                  onPressed: () => setState(_agendaSearch.clear),
                  icon: const Icon(Icons.close_rounded),
                ),
          border: const OutlineInputBorder(),
        ),
      ),
      const SizedBox(height: 10),
      Wrap(
        spacing: 8,
        children: [
          for (final entry in labels.entries)
            ChoiceChip(
              label: Text(entry.value),
              selected: _agendaFilter == entry.key,
              onSelected: (_) => setState(() => _agendaFilter = entry.key),
            ),
        ],
      ),
      const SizedBox(height: 14),
      if (days.isEmpty)
        _EmptyCard(
          _items.isEmpty ? 'Ajandanda kayıt yok.' : 'Eşleşen kayıt yok.',
        ),
      for (final entry in days.entries) ...[
        Padding(
          padding: const EdgeInsets.only(bottom: 8, top: 8),
          child: Text(
            material.formatFullDate(entry.key),
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        for (final item in entry.value) _agendaTile(item),
      ],
    ];
  }

  Widget? _reminderNotice() {
    final now = DateTime.now();
    final hasUpcoming = _items.any(
      (item) => item.reminderAt?.isAfter(now) ?? false,
    );
    final (message, action) = switch (_reminderStatus) {
      ReminderStatus.ready => (null, null),
      ReminderStatus.permissionRequired when hasUpcoming => (
        'Saatli kayıtları hatırlatmak için bildirimleri aç.',
        _requestedReminderPermission ? 'Ayarları aç' : 'Bildirimleri aç',
      ),
      ReminderStatus.permissionRequired => (null, null),
      ReminderStatus.limited => (
        'En yakın 64 bildirim hazır. Uygulamayı tekrar açtığında sıradakiler planlanır.',
        null,
      ),
      ReminderStatus.failed => (
        'Telefon bildirimleri güncellenemedi. Ajanda kayıtların cihazda duruyor.',
        'Tekrar dene',
      ),
    };
    if (message == null) return null;
    return Card(
      margin: EdgeInsets.zero,
      child: Padding(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(message),
            if (action != null)
              TextButton(
                onPressed: _changingReminderSettings || _writing
                    ? null
                    : _changeReminderSettings,
                child: Text(action),
              ),
          ],
        ),
      ),
    );
  }

  Widget _agendaTile(AgendaItem item, {bool showDate = false}) {
    final minute = item.minuteOfDay;
    final time = minute == null
        ? null
        : TimeOfDay(hour: minute ~/ 60, minute: minute % 60).format(context);
    final isFuture = item.date.isAfter(_today);
    final base = isFuture ? item.date : _today;
    final postponed = DateTime(base.year, base.month, base.day + 1);
    final subtitle = [
      if (showDate)
        MaterialLocalizations.of(context).formatMediumDate(item.date),
      if (time != null) time,
    ].join(' · ');
    return _RecordCard(
      key: ValueKey('item-${item.id}'),
      title: item.title,
      subtitle: subtitle.isEmpty ? null : subtitle,
      done: item.done,
      onChanged: _writing
          ? null
          : (value) => _change(() => _store.saveItem(item.withDone(value))),
      actions: {
        if (!_writing) ...{
          'Düzenle': () => _editItem(item),
          if (!item.done && !postponed.isAfter(lastAgendaDay))
            (isFuture ? 'Bir gün ertele' : 'Yarına ertele'): () =>
                _postpone(item, postponed),
          if (!_openingCalendar)
            'Telefon takvimine ekle': () => _openCalendar(item),
          'Sil': () => _confirmDelete(() => _store.deleteItem(item.id!)),
        },
      },
    );
  }

  Widget _habitTile(Habit habit, {bool canDelete = false}) {
    return _RecordCard(
      key: ValueKey('habit-${habit.id}'),
      title: habit.title,
      done: habit.completedOn == dayKey(_today),
      onChanged: _writing ? null : (value) => _setHabit(habit, value),
      actions: {
        if (canDelete && !_writing)
          'Sil': () => _confirmDelete(() => _store.deleteHabit(habit.id)),
      },
    );
  }
}

class _Brand extends StatelessWidget {
  const _Brand();

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: const Color(0xFFE7EADF),
          borderRadius: BorderRadius.circular(15),
        ),
        child: const Icon(Icons.spa_rounded, color: Color(0xFF55735C)),
      ),
      const SizedBox(width: 11),
      Text('günlük', style: Theme.of(context).textTheme.titleLarge),
    ],
  );
}

class _RecordCard extends StatelessWidget {
  const _RecordCard({
    super.key,
    required this.title,
    required this.done,
    required this.onChanged,
    this.subtitle,
    this.actions = const {},
  });

  final String title;
  final bool done;
  final ValueChanged<bool>? onChanged;
  final String? subtitle;
  final Map<String, VoidCallback> actions;

  @override
  Widget build(BuildContext context) => Card(
    margin: const EdgeInsets.only(bottom: 8),
    color: const Color(0xFFFFFEFC),
    elevation: 0,
    child: Row(
      children: [
        Expanded(
          child: CheckboxListTile(
            value: done,
            onChanged: onChanged == null
                ? null
                : (value) => onChanged!(value ?? false),
            controlAffinity: ListTileControlAffinity.leading,
            title: Text(
              title,
              style: TextStyle(
                decoration: done ? TextDecoration.lineThrough : null,
              ),
            ),
            subtitle: subtitle == null ? null : Text(subtitle!),
          ),
        ),
        if (actions.isNotEmpty)
          PopupMenuButton<VoidCallback>(
            tooltip: 'Kayıt seçenekleri',
            onSelected: (action) => action(),
            itemBuilder: (context) => [
              for (final action in actions.entries)
                PopupMenuItem(value: action.value, child: Text(action.key)),
            ],
          ),
      ],
    ),
  );
}

class _EmptyCard extends StatelessWidget {
  const _EmptyCard(this.message);

  final String message;

  @override
  Widget build(BuildContext context) => Card(
    margin: EdgeInsets.zero,
    color: const Color(0xFFFFFEFC),
    elevation: 0,
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Row(
        children: [
          const Icon(Icons.spa_outlined, color: Color(0xFF55735C)),
          const SizedBox(width: 12),
          Expanded(child: Text(message)),
        ],
      ),
    ),
  );
}
