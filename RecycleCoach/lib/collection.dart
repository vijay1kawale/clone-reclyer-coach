import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:timezone/timezone.dart' as tz;

import 'data.dart';
import 'style.dart';

const deviceChannel = MethodChannel('com.eprbox.recyclecoach/device');

class ReminderService {
  final plugin = FlutterLocalNotificationsPlugin();

  AndroidFlutterLocalNotificationsPlugin get android =>
      plugin.resolvePlatformSpecificImplementation<
          AndroidFlutterLocalNotificationsPlugin>()!;

  Future<void> initialize() => plugin.initialize(
        const InitializationSettings(
            android: AndroidInitializationSettings('ic_notification')),
      );

  Future<bool> allowed() async =>
      await android.areNotificationsEnabled() ?? false;

  Future<bool> request() async =>
      await allowed() ||
      (await android.requestNotificationsPermission() ?? false);

  Future<void> sync(CoachStore store, PickupReminders settings) async {
    await plugin.cancelAll();
    if (!settings.enabled || settings.mode == null || !await allowed()) return;
    final zone = tz.getLocation(store.selectedMunicipality.timeZone);
    final now = tz.TZDateTime.now(zone);
    for (final collection in upcomingReminderDays(dateOnly(now), 12)) {
      final date = collection.date;
      final grouped = <(int, bool), List<WasteStream>>{};
      for (final stream in collection.streams.where(reminderStreams.contains)) {
        final hours = settings.hoursFor(stream);
        if (hours != null) {
          final isEvent = stream == WasteStream.holiday ||
              stream == WasteStream.christmasTrees;
          (grouped[(hours, isEvent)] ??= []).add(stream);
        }
      }
      for (final entry in grouped.entries) {
        final (hours, isEvent) = entry.key;
        final at = tz.TZDateTime(
            zone, date.year, date.month, date.day, isEvent ? 0 : 7);
        final due = at.subtract(Duration(hours: hours));
        if (!due.isAfter(now)) continue;
        final dateKey = date.difference(DateTime.utc(2026)).inDays;
        await plugin.zonedSchedule(
          dateKey * 1000 + hours * 2 + (isEvent ? 1 : 0),
          isEvent ? 'Upcoming event' : 'Upcoming collection',
          '${entry.value.map((stream) => stream.label).join(' and ')} • '
          '${DateFormat('EEEE, MMMM d').format(date)}'
          '${isEvent ? '' : ' at 7 a.m.'}',
          due,
          const NotificationDetails(
              android: AndroidNotificationDetails(
            'collection_reminders',
            'Collection reminders',
            channelDescription:
                'Reminders for verified waste collections',
          )),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
        );
      }
    }
  }
}

String collectionDate(DateTime date) => DateFormat('EEEE, MMMM d').format(date);

class StreamRow extends StatelessWidget {
  const StreamRow(this.stream, {super.key, this.compact = false});

  final WasteStream stream;
  final bool compact;

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.symmetric(vertical: compact ? 8 : 12),
        child: Row(children: [
          CircleAvatar(
            radius: compact ? 13 : 20,
            backgroundColor: stream.color,
            foregroundColor: Colors.white,
            child: Icon(stream.bin, size: compact ? 16 : 25),
          ),
          const SizedBox(width: 15),
          Expanded(
              child: compact
                  ? Text.rich(TextSpan(children: [
                      TextSpan(
                          text: stream.label,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      if (stream != WasteStream.holiday)
                        const TextSpan(text: ' - 7 a.m.'),
                    ]))
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                          heading(stream.label, size: 17),
                          if (stream != WasteStream.holiday)
                            const Padding(
                                padding: EdgeInsets.only(top: 6),
                                child: Text('7 a.m.')),
                        ])),
        ]),
      );
}

class SchedulePreview extends StatefulWidget {
  const SchedulePreview(
      {super.key, required this.days, required this.onCalendar});

  final List<CollectionDay> days;
  final ValueChanged<DateTime> onCalendar;

  @override
  State<SchedulePreview> createState() => _SchedulePreviewState();
}

class _SchedulePreviewState extends State<SchedulePreview> {
  final controller = PageController();
  int index = 0;

  @override
  void dispose() {
    controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Panel(
        padding: const EdgeInsets.fromLTRB(25, 20, 25, 14),
        child: widget.days.isEmpty
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                      'A verified collection schedule has not been added for this city yet.'),
                  const SizedBox(height: 10),
                  TextLink('View Calendar',
                      () => widget.onCalendar(DateTime.now()),
                      underline: true),
                ],
              )
            : Column(children: [
          SizedBox(
            height: MediaQuery.textScalerOf(context)
                .scale(widget.days[index].streams.length > 2 ? 164 : 128),
            child: PageView.builder(
              controller: controller,
              itemCount: widget.days.length,
              onPageChanged: (value) => setState(() => index = value),
              itemBuilder: (context, i) {
                final day = widget.days[i];
                return ListView(
                  physics: const ClampingScrollPhysics(),
                  children: [
                    Wrap(
                      spacing: 8,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        heading(collectionDate(day.date), size: 16),
                        TextLink(
                            'View Calendar', () => widget.onCalendar(day.date),
                            underline: true),
                      ],
                    ),
                    for (var i = 0; i < day.streams.length; i++) ...[
                      if (i > 0) const Divider(height: 1),
                      StreamRow(day.streams[i], compact: true),
                    ],
                  ],
                );
              },
            ),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.center, children: [
            for (var i = 0; i < widget.days.length; i++)
              Semantics(
                label: 'Collection ${i + 1}',
                button: true,
                selected: i == index,
                child: InkWell(
                  onTap: () => controller.animateToPage(i,
                      duration: const Duration(milliseconds: 220),
                      curve: Curves.easeOut),
                  child: Padding(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 3, vertical: 7),
                    child: Icon(
                        i == index
                            ? Icons.radio_button_checked
                            : Icons.radio_button_unchecked,
                        size: 12,
                        color: ink),
                  ),
                ),
              ),
          ]),
        ]),
      );
}

class CalendarBody extends StatefulWidget {
  const CalendarBody(
      {super.key,
      required this.store,
      required this.initialDate,
      required this.onReport,
      required this.onReminders});

  final CoachStore store;
  final DateTime initialDate;
  final VoidCallback onReport;
  final VoidCallback onReminders;

  @override
  State<CalendarBody> createState() => _CalendarBodyState();
}

class _CalendarBodyState extends State<CalendarBody> {
  late DateTime selected = widget.initialDate;
  late DateTime month = DateTime.utc(selected.year, selected.month);

  void moveMonth(int offset) => setState(() {
        month = DateTime.utc(month.year, month.month + offset);
        selected = DateTime.utc(month.year, month.month, 1);
      });

  @override
  Widget build(BuildContext context) {
    final today = municipalityToday(widget.store.selectedMunicipality);
    final first = month.subtract(Duration(days: month.weekday % 7));
    final monthDays = DateTime.utc(month.year, month.month + 1, 0).day;
    final weeks = (monthDays + month.weekday % 7 + 6) ~/ 7;
    final day = collectionFor(selected);
    final monthStreams = <WasteStream>{
      for (var dayNumber = 1; dayNumber <= monthDays; dayNumber++)
        ...collectionFor(DateTime.utc(month.year, month.month, dayNumber))
            .streams,
    };

    return ListView(
        padding: const EdgeInsets.fromLTRB(gutter, 10, gutter, 20),
        children: [
          TextLink('Report an issue', widget.onReport,
              icon: Icons.error_outline,
              color: const Color(0xffff181a),
              underline: true),
          const SizedBox(height: 7),
          heading(widget.store.displayAddress, size: 17),
          const SizedBox(height: 14),
          Panel(
              child: Column(children: [
            Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
              IconButton(
                  tooltip: 'Previous month',
                  onPressed: () => moveMonth(-1),
                  icon: const Icon(Icons.arrow_left)),
              Flexible(
                  child: Text(DateFormat('MMMM yyyy').format(month),
                      textAlign: TextAlign.center,
                      style: const TextStyle(fontSize: 17))),
              IconButton(
                  tooltip: 'Next month',
                  onPressed: () => moveMonth(1),
                  icon: const Icon(Icons.arrow_right)),
            ]),
            Row(children: [
              for (final label in ['S', 'M', 'T', 'W', 'T', 'F', 'S'])
                Expanded(child: Center(child: Text(label))),
            ]),
            const SizedBox(height: 9),
            for (var week = 0; week < weeks; week++)
              Row(children: [
                for (var weekday = 0; weekday < 7; weekday++)
                  Expanded(
                      child: dayCell(
                          first.add(Duration(days: week * 7 + weekday)),
                          today)),
              ]),
            const Divider(height: 23),
            Wrap(spacing: 15, runSpacing: 5, children: [
              for (final stream
                  in calendarLegendStreams.where(monthStreams.contains))
                Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(stream.marker, color: stream.color, size: 13),
                  const SizedBox(width: 3),
                  Text(stream.label, style: const TextStyle(fontSize: 12)),
                ]),
            ]),
          ])),
          const SizedBox(height: 20),
          Panel(
              padding: const EdgeInsets.all(25),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Wrap(
                      spacing: 7,
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        heading(collectionDate(day.date), size: 16),
                        TextLink('Edit Reminders', widget.onReminders,
                            icon: Icons.edit_outlined, underline: true),
                      ]),
                  if (day.streams.isEmpty)
                    const Padding(
                        padding: EdgeInsets.symmetric(vertical: 15),
                        child: Text(
                            'A verified collection schedule has not been added for this city yet.')),
                  for (final stream in day.streams) StreamRow(stream),
                ],
              )),
        ]);
  }

  Widget dayCell(DateTime day, DateTime today) {
    final inMonth = day.month == month.month;
    final streams =
        inMonth ? collectionFor(day).streams : const <WasteStream>[];
    return Semantics(
      label: collectionDate(day),
      selected: day == selected,
      child: InkWell(
        onTap: inMonth ? () => setState(() => selected = day) : null,
        child: Container(
          constraints: const BoxConstraints(minHeight: 59),
          padding: const EdgeInsets.symmetric(vertical: 6),
          decoration: BoxDecoration(
            color: day == selected ? const Color(0xffeef4fe) : null,
            borderRadius: BorderRadius.circular(6),
          ),
          child: Column(children: [
            Text('${day.day}',
                style: TextStyle(
                  color: inMonth ? ink : const Color(0xffc8cbd0),
                  fontWeight: day == today || day == selected
                      ? FontWeight.w800
                      : FontWeight.w400,
                )),
            if (streams.isNotEmpty)
              Wrap(alignment: WrapAlignment.center, children: [
                for (final stream in streams)
                  Icon(stream.marker, color: stream.color, size: 11),
              ]),
          ]),
        ),
      ),
    );
  }
}

class RemindersBody extends StatefulWidget {
  const RemindersBody({super.key, required this.store, required this.service});

  final CoachStore store;
  final ReminderService service;

  @override
  State<RemindersBody> createState() => _RemindersBodyState();
}

class _RemindersBodyState extends State<RemindersBody>
    with WidgetsBindingObserver {
  late bool enabled = widget.store.reminders.enabled;
  late ReminderMode? mode = widget.store.reminders.mode;
  late int hours = widget.store.reminders.hours;
  late final custom = Map<String, int>.of(widget.store.reminders.custom);
  bool? allowed;
  bool saving = false;
  bool saveAgain = false;
  Timer? saveTimer;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    refreshPermission();
  }

  @override
  void dispose() {
    saveTimer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) refreshPermission();
  }

  Future<void> refreshPermission() async {
    final result = await widget.service.allowed();
    if (!mounted) return;
    final permissionWasGranted = allowed == false && result;
    setState(() => allowed = result);
    if (permissionWasGranted && enabled && mode != null) queueSave();
  }

  Future<void> requestPermission() async {
    final result = await widget.service.request();
    if (!result) await deviceChannel.invokeMethod<void>('notificationSettings');
    if (mounted) setState(() => allowed = result);
  }

  void queueSave() {
    saveTimer?.cancel();
    saveTimer = Timer(const Duration(milliseconds: 300), () {
      unawaited(save());
    });
  }

  void updateMode(ReminderMode value) {
    setState(() {
      if (value == ReminderMode.custom &&
          mode != ReminderMode.custom &&
          custom.isEmpty) {
        for (final stream in reminderStreams) {
          custom[stream.name] = hours;
        }
      }
      mode = value;
    });
    queueSave();
  }

  void updateStream(WasteStream stream, bool value) {
    setState(() {
      if (value) {
        custom.putIfAbsent(stream.name, () => hours);
      } else {
        custom.remove(stream.name);
      }
    });
    queueSave();
  }

  Future<void> save() async {
    if (saving) {
      saveAgain = true;
      return;
    }
    setState(() => saving = true);
    final settings = PickupReminders(
        enabled: enabled, mode: mode, hours: hours, custom: custom);
    try {
      if (enabled && mode != null && allowed != true) {
        final result = await widget.service.request();
        if (mounted) setState(() => allowed = result);
      }
      await widget.store.saveReminders(settings);
      await widget.service.sync(widget.store, settings);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Your reminder updates have been saved.')));
    } on PlatformException {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text(
              'Android could not schedule your reminders. Try saving again.')));
    } finally {
      if (mounted) {
        setState(() => saving = false);
        if (saveAgain) {
          saveAgain = false;
          queueSave();
        }
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListView(children: [
        if (allowed == false)
          Material(
            color: navy,
            child: ListTile(
              onTap: requestPermission,
              leading: const Icon(Icons.info_outline, color: Colors.white),
              trailing: const Icon(Icons.chevron_right, color: Colors.white),
              title: const Text(
                  'To receive collection reminders, please grant Push Notification permission to Recycle Coach app.',
                  style: TextStyle(color: Colors.white, height: 1.4)),
            ),
          ),
        Padding(
            padding: const EdgeInsets.all(gutter),
            child: Panel(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                        'Reminders will be scheduled after a verified collection calendar is added for your city.'),
                    const SizedBox(height: 14),
                    Row(children: [
                      const CircleAvatar(
                          radius: 15,
                          backgroundColor: ink,
                          foregroundColor: Colors.white,
                          child: Icon(Icons.home_outlined, size: 19)),
                      const SizedBox(width: 10),
                      heading('Home', size: 17),
                    ]),
                    const SizedBox(height: 15),
                    SwitchListTile(
                      contentPadding: EdgeInsets.zero,
                      value: enabled,
                      title: const Text('Receive pick-up and event reminders'),
                      onChanged: (value) => setState(() {
                        enabled = value;
                        queueSave();
                      }),
                    ),
                    if (enabled) ...[
                      const SizedBox(height: 20),
                      heading('Reminder Settings', size: 17),
                      for (final setting in ReminderMode.values)
                        RadioListTile<ReminderMode>(
                          contentPadding: EdgeInsets.zero,
                          value: setting,
                          groupValue: mode,
                          title: Text(setting == ReminderMode.all
                              ? 'Remind me this far in advance.'
                              : 'I want to customize my reminders:'),
                          onChanged: (value) {
                            if (value != null) updateMode(value);
                          },
                        ),
                      if (mode == ReminderMode.all)
                        offsetMenu(hours, (value) {
                          setState(() => hours = value);
                          queueSave();
                        })
                      else if (mode == ReminderMode.custom)
                        for (final stream in reminderStreams) ...[
                          const Divider(height: 23),
                          Row(children: [
                            CircleAvatar(
                                radius: 27,
                                backgroundColor: stream.color,
                                foregroundColor: Colors.white,
                                child: Icon(stream.bin, size: 27)),
                            const SizedBox(width: 15),
                            Expanded(child: heading(stream.label, size: 17)),
                            Switch(
                              value: custom.containsKey(stream.name),
                              onChanged: (value) => updateStream(stream, value),
                            ),
                          ]),
                          if (custom.containsKey(stream.name))
                            Padding(
                                padding:
                                    const EdgeInsets.only(top: 12, bottom: 6),
                                child:
                                    offsetMenu(custom[stream.name]!, (value) {
                                  setState(() => custom[stream.name] = value);
                                  queueSave();
                                })),
                        ],
                    ],
                    if (saving) ...[
                      const SizedBox(height: 16),
                      const LinearProgressIndicator(minHeight: 2),
                    ],
                  ]),
            )),
      ]);

  Widget offsetMenu(int selected, ValueChanged<int> changed) =>
      DropdownButtonFormField<int>(
        value: selected,
        decoration: const InputDecoration(
            border: OutlineInputBorder(), contentPadding: EdgeInsets.all(18)),
        items: [
          for (final offset in [1, 12, 24, 48, 168])
            DropdownMenuItem(
                value: offset, child: Text(reminderOffset(offset))),
        ],
        onChanged: (value) {
          if (value != null) changed(value);
        },
      );

  String reminderOffset(int hours) => switch (hours) {
        1 => '1 hour in advance',
        12 => '12 hours in advance',
        24 => '1 day in advance',
        48 => '2 days in advance',
        168 => '1 week in advance',
        _ => '$hours hours in advance',
      };
}
