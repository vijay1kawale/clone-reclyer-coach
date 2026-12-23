import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;

import 'city_directory.dart';
import 'collection.dart';
import 'content.dart';
import 'data.dart';
import 'monitoring.dart';
import 'setup.dart';
import 'style.dart';
import 'supabase_config.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  tz_data.initializeTimeZones();
  final supabase = initializeSupabase();
  final cityDirectory = await SupabaseCityDirectory.load(supabase);
  final store = CoachStore(await SharedPreferences.getInstance(),
      cityDirectory: cityDirectory);
  final reminders = ReminderService();
  try {
    await reminders.initialize();
  } on PlatformException catch (error) {
    debugPrint('Could not initialize collection reminders: ${error.code}');
  }
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
  runApp(RecycleCoachApp(store: store, reminders: reminders));
  if (store.isSetupComplete && store.reminders.enabled) {
    try {
      await reminders.sync(store, store.reminders);
    } on PlatformException catch (error) {
      debugPrint('Could not refresh collection reminders: ${error.code}');
    }
  }
}

class RecycleCoachApp extends StatelessWidget {
  const RecycleCoachApp(
      {super.key, required this.store, required this.reminders});
  final CoachStore store;
  final ReminderService reminders;

  @override
  Widget build(BuildContext context) {
    final defaults = ThemeData(brightness: Brightness.light);
    return MaterialApp(
      title: 'Recycle Coach',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        fontFamily: 'Yantramanav',
        scaffoldBackgroundColor: pale,
        colorScheme: const ColorScheme.light(
            primary: blue,
            secondary: aqua,
            surface: Colors.white,
            onSurface: ink),
        iconTheme: const IconThemeData(color: ink),
        textTheme: defaults.textTheme
            .apply(bodyColor: ink, displayColor: ink)
            .copyWith(
              bodyMedium:
                  const TextStyle(color: ink, fontSize: 15, height: 1.56),
              bodyLarge:
                  const TextStyle(color: ink, fontSize: 15, height: 1.45),
              titleMedium:
                  const TextStyle(color: ink, fontSize: 15, height: 1.32),
            ),
        textSelectionTheme:
            const TextSelectionThemeData(cursorColor: Color(0xff008374)),
        dividerTheme: const DividerThemeData(color: line, thickness: 1),
        switchTheme: SwitchThemeData(
          thumbColor: WidgetStatePropertyAll(Colors.grey.shade50),
          trackColor: WidgetStateProperty.resolveWith((states) =>
              states.contains(WidgetState.selected)
                  ? blue
                  : Colors.grey.shade400),
        ),
      ),
      home: AnimatedBuilder(
        animation: store,
        builder: (context, _) => !store.isSetupComplete
            ? SetupFlow(store: store)
            : CoachShell(store: store, reminders: reminders),
      ),
    );
  }
}

enum CoachScreen {
  calendar,
  material,
  settings,
  address,
  badges,
  activityPackets,
  notificationSettings,
  reminders,
  about,
  inbox,
  notification,
  helpTopic,
  article,
}

class CoachRoute {
  const CoachRoute(this.screen, [this.data]);
  final CoachScreen screen;
  final Object? data;
}

const notifications = [
  (
    'We Want Your Feedback!',
    'Help us make Recycle Coach better! Complete this short survey.'
  ),
  (
    'We Want Your Feedback',
    'Have your say! Recycle Coach is looking for feedback on the app.'
  ),
];

class CoachShell extends StatefulWidget {
  const CoachShell({super.key, required this.store, required this.reminders});
  final CoachStore store;
  final ReminderService reminders;

  @override
  State<CoachShell> createState() => _CoachShellState();
}

class _CoachShellState extends State<CoachShell> {
  final routes = <CoachRoute>[];
  int tab = 0;
  bool requesting = false;
  CoachStore get store => widget.store;

  void selectTab(int value) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      routes.clear();
      tab = value;
    });
  }

  void show(CoachScreen screen, [Object? data]) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => routes.add(CoachRoute(screen, data)));
  }

  void back() {
    if (routes.isNotEmpty) {
      setState(routes.removeLast);
    } else {
      selectTab(0);
    }
  }

  Future<void> notificationIntro(bool ask) async {
    if (requesting) return;
    requesting = true;
    try {
      if (ask) await widget.reminders.request();
    } on PlatformException catch (error) {
      debugPrint('Could not ask for notification permission: ${error.code}');
    } finally {
      requesting = false;
      await store.setFlag('saw_notification_intro', true);
    }
  }

  void editAddress(SetupStep step) {
    final navigator = Navigator.of(context);
    navigator.push(MaterialPageRoute<void>(
        builder: (_) => SetupFlow(
              store: store,
              start: step,
              onFinished: navigator.pop,
            )));
  }

  void openHelp(String topic) => show(CoachScreen.helpTopic, topic);
  void openReminders() => show(CoachScreen.reminders);

  Widget get tabBody => switch (tab) {
        1 => DiscoveryBody(
            onActivity: (index) =>
                unawaited(openActivityPacket(context, index)),
            onArticle: (index) => show(CoachScreen.article, index)),
        2 => HelpBody(store: store, onTopic: openHelp),
        3 => MonitoringBody(
            store: store,
            onCalendar: () =>
                show(CoachScreen.calendar, dateOnly(DateTime.now())),
            onReminders: openReminders,
          ),
        _ => HomeBody(
            store: store,
            onCalendar: (date) => show(CoachScreen.calendar, date),
            onMaterial: (guide) => show(CoachScreen.material, guide),
            onNotificationIntro: notificationIntro),
      };

  Widget routeBody(CoachRoute route) => switch (route.screen) {
        CoachScreen.calendar => CalendarBody(
            store: store,
            initialDate: route.data as DateTime,
            onReport: () => selectTab(2),
            onReminders: openReminders),
        CoachScreen.material =>
          MaterialBody(route.data as MaterialGuide, store: store),
        CoachScreen.settings => settings(),
        CoachScreen.address => address(),
        CoachScreen.badges => badges(),
        CoachScreen.activityPackets => activityPackets(),
        CoachScreen.notificationSettings => notificationSettings(),
        CoachScreen.reminders =>
          RemindersBody(store: store, service: widget.reminders),
        CoachScreen.about => simplePage(
            'About Us',
            'Recycle Coach helps residents find waste collection schedules, pick-up reminders, '
                'and ways to sort everyday items.\n\nThe city directory is connected to Supabase. '
                'Municipal collection schedules and company locations will appear when service data is added.'),
        CoachScreen.inbox => inbox(),
        CoachScreen.notification => notification(route.data as int),
        CoachScreen.helpTopic => HelpTopicBody(route.data as String,
            store: store, onReminders: openReminders),
        CoachScreen.article => simplePage(
            articles[route.data as int].$1, articles[route.data as int].$2),
      };

  @override
  Widget build(BuildContext context) {
    final screen = routes.lastOrNull?.screen;
    final showActions = screen == null ||
        screen == CoachScreen.calendar ||
        screen == CoachScreen.reminders ||
        screen == CoachScreen.material;
    final isHome = screen == null && tab == 0;
    final isDiscovery = screen == null && tab == 1;
    final isMonitoring = screen == null && tab == 3;
    final background = isDiscovery
        ? Colors.white
        : (screen == null || screen == CoachScreen.reminders ? gray : pale);
    return PopScope(
      canPop: tab == 0 && routes.isEmpty,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && (tab != 0 || routes.isNotEmpty)) back();
      },
      child: Scaffold(
        backgroundColor: background,
        bottomNavigationBar:
            MediaQuery.viewInsetsOf(context).bottom > 0 ? null : bottomBar(),
        body: MediaQuery.removePadding(
            context: context,
            removeTop: true,
            child: SafeArea(
                child: Column(children: [
              if (!isDiscovery && !isMonitoring)
                CoachHeader(
                  title:
                      isHome ? store.selectedMunicipality.displayName : null,
                  back: back,
                  unread: store.hasUnread,
                  inbox: showActions ? () => show(CoachScreen.inbox) : null,
                  settings:
                      showActions ? () => show(CoachScreen.settings) : null,
                ),
              Expanded(
                  child: IndexedStack(index: routes.length, children: [
                KeyedSubtree(key: ValueKey(tab), child: tabBody),
                for (final route in routes)
                  KeyedSubtree(key: ObjectKey(route), child: routeBody(route)),
              ])),
            ]))),
      ),
    );
  }

  Widget bottomBar() => Material(
        color: Colors.white,
        elevation: 2,
        shadowColor: const Color(0x35000000),
        child: SafeArea(
            top: false,
            child: Row(children: [
              for (final (index, item) in [
                (Icons.home_outlined, 'Home'),
                (Icons.lightbulb_outline, 'Discovery'),
                (Icons.help_outline, 'Help'),
                (Icons.map_outlined, 'Map'),
              ].indexed)
                Expanded(
                    child: Semantics(
                  selected: index == tab,
                  button: true,
                  child: InkWell(
                    onTap: () => selectTab(index),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 3, bottom: 2),
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Icon(item.$1,
                            size: 34,
                            color:
                                index == tab ? blue : const Color(0xff919191)),
                        Text(item.$2,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 14)),
                      ]),
                    ),
                  ),
                )),
            ])),
      );

  Widget padded(Widget child) => ListView(
        padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 25),
        children: [child],
      );

  Widget simplePage(String title, String message) => padded(Panel(
        raised: false,
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          heading(title),
          const SizedBox(height: 18),
          Text(message),
        ]),
      ));

  Widget settings() => padded(Panel(
        raised: false,
        padding: const EdgeInsets.fromLTRB(12, 27, 12, 24),
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          heading('Settings'),
          const SizedBox(height: 30),
          for (final (label, icon, screen) in [
            ('Address', Icons.location_on_outlined, CoachScreen.address),
            ('My Badges', Icons.emoji_events_outlined, CoachScreen.badges),
            (
              'Kids’ Activity Packets',
              Icons.picture_as_pdf_outlined,
              CoachScreen.activityPackets
            ),
            (
              'Notifications',
              Icons.notifications_none,
              CoachScreen.notificationSettings
            ),
            (
              'Collection reminders',
              Icons.notifications_none,
              CoachScreen.reminders
            ),
            ('About Us', Icons.help_outline, CoachScreen.about),
          ]) ...[
            const Divider(height: 1),
            ArrowRow(label,
                accent: true,
                height: 58,
                leading: Icon(icon, color: blue),
                onTap: () => show(screen)),
          ],
          const SizedBox(height: 49),
          const Text('Recycle Coach 1.0.2',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 12, color: Color(0xff555555))),
        ]),
      ));

  Widget address() => padded(Panel(
        raised: false,
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          heading('Address Details'),
          const SizedBox(height: 14),
          for (final (label, value, step) in [
            ('Country', 'India', SetupStep.country),
            ('Change City', store.selectedMunicipality.name, SetupStep.city),
            ('Location', store.displayAddress, SetupStep.address),
          ])
            Padding(
                padding: const EdgeInsets.only(bottom: 15),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Flexible(child: heading(label, size: 16)),
                        IconButton(
                            tooltip: 'Edit $label',
                            icon: const Icon(Icons.edit_outlined, color: blue),
                            onPressed: () => editAddress(step)),
                      ]),
                      Text(value),
                    ])),
          const SizedBox(height: 18),
          TextLink('Back', back, alignment: Alignment.center),
        ]),
      ));

  Widget activityPackets() {
    return padded(Panel(
      raised: false,
      padding: const EdgeInsets.fromLTRB(20, 22, 20, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          heading('Kids’ Activity Packets'),
          const SizedBox(height: 10),
          const Text(
              'Open a free printable recycling packet for your child’s age group.'),
          const SizedBox(height: 12),
          for (final (index, age) in activityAges.indexed)
            ArrowRow(
              'Ages $age',
              leading: const Icon(Icons.picture_as_pdf_outlined, color: blue),
              onTap: () => unawaited(openActivityPacket(context, index)),
            ),
        ],
      ),
    ));
  }

  Widget badges() => padded(Panel(
        raised: false,
        child: SizedBox(
          height: 160,
          child: Center(
            child: heading('No Trophies', align: TextAlign.center),
          ),
        ),
      ));

  Widget notificationSettings() => padded(Panel(
        raised: false,
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          heading('Settings - Notifications'),
          const SizedBox(height: 26),
          heading('Local Government'),
          const SizedBox(height: 12),
          notificationSwitch('Emergencies', 'emergencies'),
          notificationSwitch('General', 'general'),
          const SizedBox(height: 15),
          heading('Recycle Coach', size: 17),
          const SizedBox(height: 12),
          notificationSwitch('Learning updates', 'learning'),
          notificationSwitch('Account updates', 'account'),
        ]),
      ));

  Widget notificationSwitch(String label, String key) => SwitchListTile(
        contentPadding: EdgeInsets.zero,
        value: store.notificationEnabled(key),
        onChanged: (value) => store.setFlag(key, value),
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w700)),
      );

  Widget inbox() => padded(Panel(
        raised: false,
        padding: EdgeInsets.zero,
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          Padding(
              padding: const EdgeInsets.all(20),
              child: heading('Notifications')),
          for (final (index, notice) in notifications.indexed)
            Material(
              color:
                  store.isRead(index) ? Colors.white : const Color(0xfff1f8f8),
              child: InkWell(
                onTap: () {
                  unawaited(store.setFlag('read_$index', true));
                  show(CoachScreen.notification, index);
                },
                child: Padding(
                    padding: const EdgeInsets.all(19),
                    child: Row(children: [
                      Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            Row(children: [
                              const Icon(Icons.campaign_outlined, size: 27),
                              const SizedBox(width: 5),
                              Expanded(child: heading(notice.$1, size: 17)),
                            ]),
                            const SizedBox(height: 8),
                            Text(notice.$2),
                          ])),
                      const SizedBox(width: 8),
                      const Icon(Icons.chevron_right, size: 28),
                    ])),
              ),
            ),
          const SizedBox(height: 260),
        ]),
      ));

  Widget notification(int index) => padded(Panel(
        raised: false,
        child:
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
          heading(notifications[index].$1),
          const SizedBox(height: 16),
          Text(notifications[index].$2),
          const SizedBox(height: 20),
          PrimaryButton(
              'Give feedback', () => openHelp('Recycle Coach feedback')),
        ]),
      ));
}
