import 'package:flutter_test/flutter_test.dart';
import 'package:gunluk/agenda_query.dart';
import 'package:gunluk/agenda_store.dart';

void main() {
  final today = DateTime(2026, 12, 14);
  final items = [
    AgendaItem(title: 'İş görüşmesi', date: DateTime(2026, 12, 13)),
    AgendaItem(
      title: 'Öğle yürüyüşü',
      date: DateTime(2026, 12, 13),
      done: true,
    ),
    AgendaItem(title: 'Işık kontrolü', date: today),
    AgendaItem(title: 'Çiçek sula', date: DateTime(2026, 12, 15)),
  ];

  test('search matches Turkish letters with or without accents', () {
    expect(findAgendaItems(items, '  is gor ', AgendaFilter.all), [items[0]]);
    expect(findAgendaItems(items, 'ISIK', AgendaFilter.all), [items[2]]);
    expect(findAgendaItems(items, 'çiçek', AgendaFilter.all), [items[3]]);
    expect(findAgendaItems(items, 'bulunmaz', AgendaFilter.all), isEmpty);
  });

  test('status and search combine without changing source order', () {
    expect(findAgendaItems(items, '', AgendaFilter.pending), [
      items[0],
      items[2],
      items[3],
    ]);
    expect(findAgendaItems(items, 'ogle', AgendaFilter.completed), [items[1]]);
    expect(findAgendaItems(items, 'is', AgendaFilter.completed), isEmpty);
  });

  test('earlier records include only unfinished work before today', () {
    expect(pendingBefore(items, DateTime(2026, 12, 14, 20)), [items[0]]);
  });

  test('moving a timed record keeps its time, title and identity', () {
    final item = AgendaItem(id: 7, title: 'İş', date: today, minuteOfDay: 557);
    final date = DateTime(2026, 12, 15);
    final moved = item.onDate(date);
    expect(moved.id, 7);
    expect(moved.title, item.title);
    expect(moved.reminderAt, DateTime(2026, 12, 15, 9, 17));
    expect(moved.withDone(true).reminderAt, isNull);
  });
}
