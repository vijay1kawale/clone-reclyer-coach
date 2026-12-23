import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:latlong2/latlong.dart';
import 'package:recyclecoach/monitoring.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _sampleBin = PublicBin(
  id: 'node_1',
  point: LatLng(43.6532, -79.3832),
  name: 'Public recycling point',
  tags: <String, dynamic>{},
  kinds: <String>{'recycling'},
);

void main() {
  testWidgets('monitoring filter applies a commodity and resets',
      (tester) async {
    String selected = 'All';
    await tester.pumpWidget(MaterialApp(
      home: MonitoringFilterPage(
        selectedCommodity: 'All',
        onCommodityChanged: (value) => selected = value,
      ),
    ));

    expect(find.text('Hide full containers'), findsOneWidget);
    expect(find.text('RESET FILTER'), findsOneWidget);

    await tester.tap(find.byType(DropdownButtonFormField<String>));
    await tester.pumpAndSettle();
    await tester.tap(find.text('PAPER').last);
    await tester.pumpAndSettle();
    expect(selected, 'PAPER');

    await tester.tap(find.text('RESET FILTER'));
    await tester.pumpAndSettle();
    expect(selected, 'All');
  });

  testWidgets('report choices open the detail form and image options',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(const MaterialApp(
      home: ReportIssueTypePage(bin: _sampleBin),
    ));

    for (final issue in [
      'Bin damaged',
      'Bin inaccessible',
      'Bin site polluted',
      'Sack damaged',
      'Bin lid damaged',
      'Bin full',
      'Other problem',
    ]) {
      expect(find.text(issue), findsOneWidget);
    }

    await tester.tap(find.text('Bin full'));
    await tester.pumpAndSettle();
    expect(find.text('Issue: Bin full'), findsOneWidget);
    expect(find.text('RFID code (optional)'), findsOneWidget);
    expect(find.text('Add image'), findsOneWidget);

    await tester.tap(find.text('Add image'));
    await tester.pumpAndSettle();
    expect(find.text('Take a photo'), findsOneWidget);
    expect(find.text('Choose from gallery'), findsOneWidget);
  });

  testWidgets('report saves an explicitly unsent local draft', (tester) async {
    await tester.binding.setSurfaceSize(const Size(412, 915));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    SharedPreferences.setMockInitialValues({});
    await tester.pumpWidget(const MaterialApp(
      home: ReportBinPage(
        bin: _sampleBin,
        initialIssue: 'Bin full',
      ),
    ));

    await tester.ensureVisible(find.text('Save report draft'));
    await tester.tap(find.text('Save report draft'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 500));
    expect(find.text('Draft saved on this phone'), findsOneWidget);

    final prefs = await SharedPreferences.getInstance();
    final drafts = prefs.getStringList('monitoring_issue_drafts')!;
    expect(drafts, hasLength(1));
    final savedDraft = jsonDecode(drafts.single) as Map<String, dynamic>;
    expect(savedDraft['issue'], 'Bin full');
    expect(savedDraft['sent'], isFalse);

    await tester.tap(find.text('Done'));
    await tester.pump(const Duration(milliseconds: 500));
  });
}
