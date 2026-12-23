import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:recyclecoach/collection.dart';
import 'package:recyclecoach/data.dart';
import 'package:recyclecoach/main.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;

class _TestCityDirectory implements CityDirectory {
  const _TestCityDirectory();

  static const cities = [
    Municipality(
        id: 'lgd:test-pune',
        name: 'Pune',
        region: 'Maharashtra',
        regionCode: '27'),
  ];

  @override
  List<Municipality> get preview => cities;

  @override
  Future<List<Municipality>> search(String query, {int limit = 50}) async =>
      findMunicipalities(cities, query).take(limit).toList();

  @override
  Future<List<TransferStation>> transferStations(String municipalityId) async =>
      const [];
}

void main() {
  setUpAll(tz_data.initializeTimeZones);

  testWidgets('consent and address selection unlock the dashboard',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({'saw_notification_intro': true});
    final store = CoachStore(await SharedPreferences.getInstance(),
        cityDirectory: const _TestCityDirectory());
    await tester.pumpWidget(
        RecycleCoachApp(store: store, reminders: ReminderService()));

    Future<void> tap(String label) async {
      final item = find.text(label).last;
      await tester.ensureVisible(item);
      await tester.tap(item);
      await tester.pumpAndSettle();
    }

    await tap('View your waste and recycling information');
    expect(
        tester
            .widget<FilledButton>(find.widgetWithText(FilledButton, 'I Agree'))
            .onPressed,
        isNull);
    await tap('I have read and agree to the Privacy Policy.');
    await tap('I Agree');
    await tap('India');
    await tester.enterText(find.byType(TextField), 'Pune');
    await tester.pumpAndSettle();
    await tap('Pune, Maharashtra, India');
    await tap('Continue');
    await tap('Continue');
    expect(store.selectedMunicipality.name, 'Pune');
    expect(store.address, isNull);
    expect(find.text('Toronto, ON'), findsNothing);

    await tester.enterText(find.byType(TextField), 'glass');
    await tester.pumpAndSettle();
    await tap('Glass Bottles and Jars');
    expect(find.text('Recycling'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Collection Requirements'));
    await tester.pumpAndSettle();
    expect(find.text('Recycling Collection Requirements'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Drop-off, Locations'));
    await tester.pumpAndSettle();
    expect(
        find.text('No company or drop-off locations have been added for this city yet.'),
        findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Collection Requirements'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tap('View Calendar');
    expect(find.text('Pune, Maharashtra'), findsOneWidget);
    final month = find.textContaining(RegExp(r'^[A-Z][a-z]+ \d{4}$'));
    final oldMonth = tester.widget<Text>(month).data;
    await tester.tap(find.byTooltip('Next month'));
    await tester.pumpAndSettle();
    expect(tester.widget<Text>(month).data, isNot(oldMonth));

    await tester.tap(find.byTooltip('Back'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Settings'));
    await tester.pumpAndSettle();
    await tap('My Badges');
    expect(find.text('No Trophies'), findsOneWidget);
  });

  test('collection placeholders do not invent city pickup dates', () {
    expect(upcomingCollections(DateTime.utc(2026, 12, 12), 2), isEmpty);
    expect(collectionFor(DateTime.utc(2026, 12, 15)).streams, isEmpty);
    expect(upcomingReminderDays(DateTime.utc(2026, 12, 12), 2), isEmpty);
  });
}
