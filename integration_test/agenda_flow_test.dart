import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gunluk/agenda_store.dart';
import 'package:gunluk/main.dart';
import 'package:gunluk/reminder_service.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:sqflite/sqflite.dart';

const _fixturePrefix = 'Günlük QA';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  final store = AgendaStore();
  final notifications = FlutterLocalNotificationsPlugin();

  Future<void> clearFixtures() async {
    for (final item in await store.readItems()) {
      if (item.title.startsWith(_fixturePrefix)) {
        await store.deleteItem(item.id!);
        await notifications.cancel(id: item.id!);
      }
    }
    for (final habit in await store.readHabits()) {
      if (habit.title.startsWith(_fixturePrefix)) {
        await store.deleteHabit(habit.id);
      }
    }
  }

  setUp(() async {
    final path = await getDatabasesPath();
    if (!path.split('/').contains('com.example.gunluk.test')) {
      fail('Run this suite on Android with GUNLUK_TEST_APP=1.');
    }
    await clearFixtures();
    addTearDown(clearFixtures);
  });

  testWidgets('earlier work, creation, edit, postpone, filter and delete', (
    tester,
  ) async {
    final now = DateTime.now();
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    final tomorrow = DateTime(now.year, now.month, now.day + 1);
    const earlier = 'Günlük QA Dünkü iş';
    const completed = 'Günlük QA Dünkü tamamlanan';
    const title = 'Günlük QA Plan';
    const updated = 'Günlük QA Çiçek sula';
    await store.saveItem(AgendaItem(title: earlier, date: yesterday));
    await store.saveItem(
      AgendaItem(title: completed, date: yesterday, done: true),
    );
    await tester.pumpWidget(const GunlukApp());

    await _waitFor(
      tester,
      () async => find.text('Önceki günlerden').evaluate().isNotEmpty,
    );
    await _tap(tester, find.text('Önceki günlerden'));
    expect(find.text(earlier), findsOneWidget);
    expect(find.text(completed), findsNothing);
    await _tap(tester, find.text('Önceki günlerden'));

    await _tap(tester, find.text('Aklındakini ekle'));
    await tester.enterText(find.byType(TextFormField), title);
    await _tap(tester, find.text('Kaydet'));
    await _waitFor(tester, () async => find.text(title).evaluate().isNotEmpty);
    final id = (await store.readItems())
        .singleWhere((item) => item.title == title)
        .id!;
    final row = find.byKey(ValueKey('item-$id'));
    final menu = find.descendant(
      of: row,
      matching: find.byTooltip('Kayıt seçenekleri'),
    );

    await _tap(tester, menu);
    await _tap(tester, find.text('Düzenle'));
    await tester.enterText(find.byType(TextFormField), updated);
    await _tap(tester, find.text('Kaydet'));
    await _waitFor(
      tester,
      () async => find.text(updated).evaluate().isNotEmpty,
    );

    await _tap(tester, menu);
    await _tap(tester, find.text('Yarına ertele'));
    await _waitFor(tester, () async => row.evaluate().isEmpty);
    expect(
      (await store.readItems()).singleWhere((item) => item.id == id).date,
      tomorrow,
    );
    await _tap(tester, find.widgetWithText(NavigationDestination, 'Ajanda'));
    await tester.enterText(
      find.byKey(const ValueKey('agenda-search')),
      'cicek sula',
    );
    FocusManager.instance.primaryFocus?.unfocus();
    await tester.pumpAndSettle();
    expect(find.text(updated), findsOneWidget);
    expect(find.text(earlier), findsNothing);

    await _tap(
      tester,
      find.descendant(of: row, matching: find.byType(CheckboxListTile)),
    );
    await _waitFor(tester, () async {
      return (await store.readItems())
          .singleWhere((item) => item.id == id)
          .done;
    });
    await _tap(tester, find.text('Bekleyen'));
    expect(find.text('Eşleşen kayıt yok.'), findsOneWidget);
    await _tap(tester, find.text('Tamamlanan'));
    expect(find.text(updated), findsOneWidget);
    await _tap(tester, menu);
    await _tap(tester, find.text('Sil'));
    await _tap(tester, find.widgetWithText(FilledButton, 'Sil'));
    await _waitFor(tester, () async {
      return !(await store.readItems()).any((item) => item.id == id);
    });
    await tester.pumpWidget(const SizedBox.shrink());
  });

  testWidgets('Android schedules, replaces and cancels a reminder', (
    tester,
  ) async {
    final now = DateTime.now();
    const title = 'Günlük QA Bildirim';
    await store.saveItem(
      AgendaItem(
        title: title,
        date: DateTime(now.year, now.month, now.day + 1),
        minuteOfDay: 617,
      ),
    );
    final item = (await store.readItems()).singleWhere(
      (value) => value.title == title,
    );
    final service = ReminderService();

    expect(await service.sync([item]), ReminderStatus.ready);
    final original = (await notifications.pendingNotificationRequests())
        .singleWhere((entry) => entry.id == item.id);
    expect(original.title, title);
    expect(
      original.payload,
      endsWith(':${item.reminderAt!.millisecondsSinceEpoch}'),
    );

    final moved = item.onDate(DateTime(now.year, now.month, now.day + 2));
    await store.saveItem(moved);
    expect(await service.sync([moved]), ReminderStatus.ready);
    final replaced = (await notifications.pendingNotificationRequests())
        .singleWhere((entry) => entry.id == item.id);
    expect(
      replaced.payload,
      endsWith(':${moved.reminderAt!.millisecondsSinceEpoch}'),
    );

    await store.saveItem(moved.withDone(true));
    expect(await service.sync(await store.readItems()), ReminderStatus.ready);
    expect(await notifications.pendingNotificationRequests(), isEmpty);

    await store.saveItem(moved);
    expect(await service.sync(await store.readItems()), ReminderStatus.ready);
    expect(
      (await notifications.pendingNotificationRequests()).single.id,
      item.id,
    );

    await store.deleteItem(item.id!);
    expect(await service.sync(await store.readItems()), ReminderStatus.ready);
    expect(await notifications.pendingNotificationRequests(), isEmpty);
  });

  testWidgets('a habit remembers today and can be checked again tomorrow', (
    tester,
  ) async {
    const title = 'Günlük QA Bir bardak su iç';
    await tester.pumpWidget(const GunlukApp());
    await _waitFor(
      tester,
      () async => find.text('Aklındakini ekle').evaluate().isNotEmpty,
    );
    await _tap(
      tester,
      find.widgetWithText(NavigationDestination, 'Alışkanlıklar'),
    );
    await _tap(tester, find.text('Alışkanlık ekle'));
    await tester.enterText(find.byType(TextFormField), title);
    await _tap(tester, find.text('Kaydet'));
    await _waitFor(tester, () async => find.text(title).evaluate().isNotEmpty);
    final habit = (await store.readHabits()).singleWhere(
      (value) => value.title == title,
    );
    final checkbox = find.descendant(
      of: find.byKey(ValueKey('habit-${habit.id}')),
      matching: find.byType(CheckboxListTile),
    );
    await _tap(tester, checkbox);
    await _waitFor(tester, () async {
      return (await store.readHabits())
              .singleWhere((value) => value.id == habit.id)
              .completedOn ==
          dayKey(DateTime.now());
    });
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const GunlukApp());
    await _waitFor(tester, () async => checkbox.evaluate().isNotEmpty);
    expect(tester.widget<CheckboxListTile>(checkbox).value, isTrue);

    final now = DateTime.now();
    final yesterday = DateTime(now.year, now.month, now.day - 1);
    await store.setHabitDone(habit.id, dayKey(yesterday));
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pumpWidget(const GunlukApp());
    await _waitFor(tester, () async => checkbox.evaluate().isNotEmpty);
    expect(tester.widget<CheckboxListTile>(checkbox).value, isFalse);
    await tester.pumpWidget(const SizedBox.shrink());
  });
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.ensureVisible(finder);
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

Future<void> _waitFor(
  WidgetTester tester,
  Future<bool> Function() condition,
) async {
  for (var attempt = 0; attempt < 100; attempt++) {
    if (await condition()) {
      await tester.pumpAndSettle();
      return;
    }
    await tester.pump(const Duration(milliseconds: 50));
  }
  fail('The expected agenda state was not reached.');
}
