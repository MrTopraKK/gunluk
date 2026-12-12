import 'dart:async';

import 'package:material_ui/material_ui.dart';

import 'agenda_store.dart';
import 'entry_dialog.dart';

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
  List<AgendaItem> _items = [];
  List<Habit> _habits = [];
  DateTime _today = DateUtils.dateOnly(DateTime.now());
  Timer? _dayTimer;
  int _tab = 0;
  bool _loading = true;
  bool _writing = false;
  bool _loadFailed = false;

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
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) _updateDay();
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

  Future<void> _change(Future<void> Function() action) async {
    if (await _write(action) || !mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Değişiklik kaydedilemedi. Tekrar dene.')),
    );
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
        if (saved && mounted && !DateUtils.isSameDay(date, _today)) {
          setState(() => _tab = 1);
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
    final days = <DateTime, List<AgendaItem>>{};
    for (final item in _items) {
      (days[item.date] ??= []).add(item);
    }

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
              ] else if (_tab == 1) ...[
                if (days.isEmpty) const _EmptyCard('Ajandanda kayıt yok.'),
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
              ] else ...[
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

  Widget _agendaTile(AgendaItem item) {
    final minute = item.minuteOfDay;
    final time = minute == null
        ? null
        : TimeOfDay(hour: minute ~/ 60, minute: minute % 60).format(context);
    return _RecordCard(
      key: ValueKey('item-${item.id}'),
      title: item.title,
      subtitle: time,
      done: item.done,
      onChanged: _writing
          ? null
          : (value) => _change(() => _store.saveItem(item.withDone(value))),
      onEdit: _writing ? null : () => _editItem(item),
      onDelete: _writing
          ? null
          : () => _confirmDelete(() => _store.deleteItem(item.id!)),
    );
  }

  Widget _habitTile(Habit habit, {bool canDelete = false}) {
    return _RecordCard(
      key: ValueKey('habit-${habit.id}'),
      title: habit.title,
      done: habit.completedOn == dayKey(_today),
      onChanged: _writing ? null : (value) => _setHabit(habit, value),
      onDelete: canDelete && !_writing
          ? () => _confirmDelete(() => _store.deleteHabit(habit.id))
          : null,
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
    this.onEdit,
    this.onDelete,
  });

  final String title;
  final bool done;
  final ValueChanged<bool>? onChanged;
  final String? subtitle;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;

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
        if (onEdit != null || onDelete != null)
          PopupMenuButton<VoidCallback>(
            tooltip: 'Kayıt seçenekleri',
            onSelected: (action) => action(),
            itemBuilder: (context) => [
              if (onEdit != null)
                PopupMenuItem(value: onEdit, child: const Text('Düzenle')),
              if (onDelete != null)
                PopupMenuItem(value: onDelete, child: const Text('Sil')),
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
