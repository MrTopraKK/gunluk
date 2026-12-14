import 'agenda_store.dart';

enum AgendaFilter { all, pending, completed }

List<AgendaItem> findAgendaItems(
  Iterable<AgendaItem> items,
  String query,
  AgendaFilter filter,
) {
  final search = _searchText(query.trim());
  return items.where((item) {
    final matchesStatus = switch (filter) {
      AgendaFilter.all => true,
      AgendaFilter.pending => !item.done,
      AgendaFilter.completed => item.done,
    };
    return matchesStatus &&
        (search.isEmpty || _searchText(item.title).contains(search));
  }).toList();
}

List<AgendaItem> pendingBefore(Iterable<AgendaItem> items, DateTime day) {
  final start = DateTime(day.year, day.month, day.day);
  return [
    for (final item in items)
      if (!item.done && item.date.isBefore(start)) item,
  ];
}

String _searchText(String value) => value
    .replaceAll('İ', 'i')
    .toLowerCase()
    .replaceAll('ı', 'i')
    .replaceAll('ç', 'c')
    .replaceAll('ğ', 'g')
    .replaceAll('ö', 'o')
    .replaceAll('ş', 's')
    .replaceAll('ü', 'u');
