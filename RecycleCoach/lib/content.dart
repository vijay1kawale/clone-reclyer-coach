import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'collection.dart';
import 'data.dart';
import 'style.dart';

const reminderProblem = 'I’m not getting pick-up reminders';
const technicalProblem = 'I have a technical problem with this app';
const otherProblem = 'I have a different problem';

Future<void> shareText(BuildContext context, String text) async {
  try {
    await deviceChannel.invokeMethod<void>('share', text);
  } on PlatformException {
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Sharing is unavailable right now.')));
    }
  }
}

class HomeBody extends StatefulWidget {
  const HomeBody(
      {super.key,
      required this.store,
      required this.onCalendar,
      required this.onMaterial,
      required this.onNotificationIntro});

  final CoachStore store;
  final ValueChanged<DateTime> onCalendar;
  final ValueChanged<MaterialGuide> onMaterial;
  final Future<void> Function(bool) onNotificationIntro;

  @override
  State<HomeBody> createState() => _HomeBodyState();
}

class _HomeBodyState extends State<HomeBody> {
  final search = TextEditingController();
  final searchFocus = FocusNode();

  @override
  void dispose() {
    search.dispose();
    searchFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.store.needsNotificationIntro) return intro();
    return ListView(
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      children: [
        Stack(children: [
          const Positioned(
              left: 0, right: 0, top: 0, child: BlueWave(height: 307)),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: gutter),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  searchBox(),
                  ValueListenableBuilder(
                    valueListenable: search,
                    builder: (context, value, _) {
                      final matches = findMaterials(value.text);
                      if (value.text.trim().isNotEmpty) {
                        return Panel(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 6),
                          child: matches.isEmpty
                              ? const Padding(
                                  padding: EdgeInsets.symmetric(vertical: 15),
                                  child: Text(
                                      'No matching materials. Try a different search.'))
                              : Column(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.stretch,
                                  children: [
                                      for (final material in matches)
                                        TextLink(material.title, () {
                                          searchFocus.unfocus();
                                          search.clear();
                                          widget.onMaterial(material);
                                        }),
                                    ]),
                        );
                      }
                      return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Padding(
                                padding:
                                    const EdgeInsets.fromLTRB(5, 23, 0, 15),
                                child: heading('Schedule')),
                            SchedulePreview(
                              days: upcomingCollections(
                                  municipalityToday(
                                      widget.store.selectedMunicipality),
                                  5),
                              onCalendar: widget.onCalendar,
                            ),
                          ]);
                    },
                  ),
                ]),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(gutter, 48, gutter, 25),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            Padding(
                padding: const EdgeInsets.fromLTRB(5, 0, 0, 15),
                child: heading('We Wanted to Know...')),
            poll(),
            const SizedBox(height: 12),
            Panel(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                  heading("Who doesn't like to get pick-up reminders?",
                      size: 17),
                  const SizedBox(height: 16),
                  Image.asset(
                      'assets/original/src_screens_homepage_imgs_defaultcampaign.png',
                      height: 198,
                      fit: BoxFit.contain,
                      cacheWidth: 720,
                      excludeFromSemantics: true),
                  const SizedBox(height: 16),
                  const Text(
                      'Tell your family and friends about Recycle Coach and help spread the word.'),
                  const SizedBox(height: 20),
                  PrimaryButton(
                      'Share',
                      () => shareText(context,
                          'Recycle Coach helps you look up waste items and remember pick-up days.')),
                ])),
          ]),
        ),
      ],
    );
  }

  Widget searchBox() => Panel(
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: ValueListenableBuilder(
          valueListenable: search,
          builder: (context, value, _) => TextField(
            controller: search,
            focusNode: searchFocus,
            autocorrect: false,
            textInputAction: TextInputAction.search,
            style: const TextStyle(fontWeight: FontWeight.w700),
            decoration: InputDecoration(
              contentPadding: const EdgeInsets.symmetric(vertical: 22),
              hintText: 'What Goes Where?  (e.g Yogurt Tub)',
              hintStyle:
                  const TextStyle(color: ink, fontWeight: FontWeight.w500),
              border: InputBorder.none,
              suffixIconConstraints:
                  const BoxConstraints(minWidth: 0, minHeight: 48),
              suffixIcon: Row(mainAxisSize: MainAxisSize.min, children: [
                if (value.text.isNotEmpty)
                  IconButton(
                      tooltip: 'Clear material search',
                      onPressed: search.clear,
                      icon: const Icon(Icons.cancel_outlined,
                          size: 20, color: Color(0xff607e87))),
                IconButton(
                    tooltip: 'Search materials',
                    icon: const Icon(Icons.search, size: 29),
                    onPressed: () => value.text.isEmpty
                        ? searchFocus.requestFocus()
                        : searchFocus.unfocus()),
              ]),
            ),
          ),
        ),
      );

  Widget intro() => ListView(
        padding: const EdgeInsets.symmetric(horizontal: gutter),
        children: [
          Panel(
            raised: false,
            padding: const EdgeInsets.fromLTRB(22, 29, 22, 24),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Image.asset(
                      'assets/original/src_images_screens_intro_notifpermission.png',
                      height: 270,
                      fit: BoxFit.contain,
                      cacheWidth: 740,
                      excludeFromSemantics: true),
                  const SizedBox(height: 28),
                  heading('Get notified when it matters!',
                      align: TextAlign.center),
                  const SizedBox(height: 16),
                  const Text('Hear about program updates and recycling tips',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Color(0xff66708e))),
                  const SizedBox(height: 15),
                  PrimaryButton('Next', () => widget.onNotificationIntro(true)),
                  TextLink(
                      'Maybe later', () => widget.onNotificationIntro(false),
                      alignment: Alignment.center),
                ]),
          ),
        ],
      );

  Widget poll() => Panel(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        const Text.rich(TextSpan(children: [
          TextSpan(
              text: 'Would you rather',
              style: TextStyle(fontWeight: FontWeight.w700)),
          TextSpan(
              text:
                  '... wrap a gift with old newspapers or reuse a gift bag you received the previous year?'),
        ])),
        const SizedBox(height: 12),
        for (final (index, option)
            in ['Wrap a gift with old newspapers', 'Reuse a gift bag'].indexed)
          RadioListTile(
            value: index,
            groupValue: widget.store.poll,
            contentPadding: EdgeInsets.zero,
            title: Text(option),
            onChanged: (choice) => widget.store.vote(choice!),
          ),
        if (widget.store.poll != null) const Text('Your answer is saved.'),
      ]));
}

class MaterialBody extends StatefulWidget {
  const MaterialBody(this.material, {super.key, required this.store});

  final MaterialGuide material;
  final CoachStore store;

  @override
  State<MaterialBody> createState() => _MaterialBodyState();
}

class _MaterialBodyState extends State<MaterialBody> {
  int page = 0;
  bool openingMap = false;
  late final Future<List<TransferStation>> dropoffLocations =
      store.cityDirectory.transferStations(store.selectedMunicipality.id);

  MaterialGuide get material => widget.material;
  CoachStore get store => widget.store;

  @override
  Widget build(BuildContext context) => Column(children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(gutter, 0, gutter, 12),
          child: Panel(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: SizedBox(
                height: 66,
                child: Row(children: [
                  Expanded(
                      child: Text.rich(
                          TextSpan(children: [
                            TextSpan(
                                text: '${material.title} ',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                            if (material.title == 'Plastic Tubs')
                              const TextSpan(text: '(Yogurt Tub)'),
                          ]),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis)),
                  IconButton(
                    tooltip: 'Search for another material',
                    onPressed: () => Navigator.of(context).maybePop(),
                    icon: const Icon(Icons.close,
                        color: Color(0xff879196), size: 21),
                  ),
                ])),
          ),
        ),
        Expanded(
            child: IndexedStack(index: page, children: [
          detailPage(),
          CollectionRequirementsBody(
            stream: material.stream ?? WasteStream.recycling,
          ),
          dropoffPage(),
        ])),
        Material(
          color: Colors.white,
          child: Row(children: [
            Expanded(
                child: detailTab(
                    1, Icons.fact_check_outlined, 'Collection Requirements')),
            Expanded(
                child: detailTab(
                    2, Icons.location_on_outlined, 'Drop-off, Locations')),
          ]),
        ),
      ]);

  Widget detailPage() => ListView(
        padding: const EdgeInsets.fromLTRB(gutter, 14, gutter, 20),
        children: [
          Panel(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 20),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (material.imageAsset != null)
                    Image.asset(material.imageAsset!,
                        height: 318,
                        fit: BoxFit.contain,
                        cacheWidth: 800,
                        excludeFromSemantics: true),
                  const SizedBox(height: 12),
                  heading(material.title, size: 18),
                  const SizedBox(height: 12),
                  heading(material.destination, size: 23),
                  const SizedBox(height: 18),
                  Text(material.instructions,
                      style: const TextStyle(height: 1.58)),
                  if (material.depositNote.isNotEmpty) ...[
                    const SizedBox(height: 15),
                    Text(material.depositNote,
                        style: const TextStyle(height: 1.58)),
                  ],
                ]),
          ),
        ],
      );

  Widget detailTab(int value, IconData icon, String title) {
    final selected = page == value;
    return Semantics(
      button: true,
      selected: selected,
      label: title,
      child: InkWell(
        onTap: () => setState(() => page = value),
        child: Tooltip(
            message: title,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Icon(icon, size: 31, color: selected ? blue : ink),
            )),
      ),
    );
  }

  Widget dropoffPage() => ListView(
        padding: const EdgeInsets.fromLTRB(gutter, 14, gutter, 18),
        children: [
          Panel(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                heading('YOUR LOCATION', size: 16),
                const SizedBox(height: 4),
                Text(storeAddress()),
              ])),
          const SizedBox(height: 14),
          TextLink(
            'Use my current location',
            () => openMap(context,
                'recycling drop-off locations near ${store.selectedMunicipality.fullName}'),
            icon: Icons.my_location,
          ),
          const SizedBox(height: 12),
          FutureBuilder<List<TransferStation>>(
            future: dropoffLocations,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return const Panel(
                    child: Text(
                        'Company locations could not be loaded. Check your connection and try again.'));
              }
              final locations = snapshot.data ?? const <TransferStation>[];
              if (locations.isEmpty) {
                return const Panel(
                    child: Text(
                        'No company or drop-off locations have been added for this city yet.'));
              }
              return Column(children: [
                for (final location in locations)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Panel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          heading(location.name, size: 17),
                          const SizedBox(height: 8),
                          Text(location.address),
                          if (location.postalCode?.isNotEmpty ?? false)
                            Text(location.postalCode!),
                          if (location.acceptedStreams.isNotEmpty) ...[
                            const SizedBox(height: 8),
                            Text(
                                'Accepts: ${location.acceptedStreams.join(', ')}'),
                          ],
                          const SizedBox(height: 9),
                          Align(
                            alignment: Alignment.centerRight,
                            child: TextButton(
                              onPressed: openingMap
                                  ? null
                                  : () => openMap(
                                      context,
                                      location.latitude != null &&
                                              location.longitude != null
                                          ? '${location.latitude},${location.longitude}'
                                          : '${location.address}, ${store.selectedMunicipality.fullName}'),
                              child: const Text('Get Directions'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ]);
            },
          ),
        ],
      );

  String storeAddress() => store.displayAddress;

  Future<void> openMap(BuildContext context, String query) async {
    if (openingMap) return;
    setState(() => openingMap = true);
    try {
      await deviceChannel.invokeMethod<void>('openMap', query);
    } on PlatformException {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('A maps app is not available right now.')));
      }
    } finally {
      if (mounted) setState(() => openingMap = false);
    }
  }
}

class CollectionRequirementsBody extends StatelessWidget {
  const CollectionRequirementsBody({super.key, required this.stream});

  final WasteStream stream;

  String get collectionInstructions => switch (stream) {
        WasteStream.recycling =>
          'Separate clean, dry recyclable materials according to the instructions '
              'published by your city or waste service provider.',
        WasteStream.organics =>
          'Use an organics container only for materials accepted by your local service provider.',
        WasteStream.yard =>
          'Check your local service provider for accepted yard waste and container rules.',
        WasteStream.garbage =>
          'Use the household waste container designated by your local service provider.',
        WasteStream.holiday =>
          'Check local service notices for holiday collection changes.',
        WasteStream.christmasTrees =>
          'Follow the seasonal collection instructions published by your local provider.',
      };

  String get setOutDescription => switch (stream) {
        WasteStream.recycling ||
        WasteStream.garbage ||
        WasteStream.organics =>
          'Set items out at the time and place specified by your local service provider.',
        WasteStream.yard =>
          'Set accepted yard waste out only during the scheduled local collection.',
        WasteStream.holiday =>
          'Check your local calendar for any updated collection day.',
        WasteStream.christmasTrees =>
          'Follow the local seasonal collection instructions.',
      };

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.fromLTRB(gutter, 14, gutter, 20),
        children: [
          Panel(
            padding: const EdgeInsets.fromLTRB(20, 28, 20, 29),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  heading('Recycling Collection Requirements'),
                  const SizedBox(height: 42),
                  Row(children: [
                    const Icon(Icons.schedule, size: 21),
                    const SizedBox(width: 7),
                    Expanded(child: heading('Set-out Time', size: 17)),
                    heading('7 a.m.', size: 23),
                  ]),
                  const SizedBox(height: 19),
                  Text(collectionInstructions),
                  const SizedBox(height: 23),
                  heading('Set-out description', size: 19),
                  const SizedBox(height: 9),
                  Text(setOutDescription),
                ]),
          ),
        ],
      );
}

class StreamDestination extends StatelessWidget {
  const StreamDestination(this.stream, {super.key});
  final WasteStream stream;

  @override
  Widget build(BuildContext context) => Row(children: [
        CircleAvatar(
            backgroundColor: stream.color,
            foregroundColor: Colors.white,
            child: Icon(stream.bin)),
        const SizedBox(width: 13),
        Expanded(child: heading(stream.label, size: 19)),
      ]);
}

class HelpBody extends StatelessWidget {
  const HelpBody({super.key, required this.store, required this.onTopic});
  final CoachStore store;
  final ValueChanged<String> onTopic;

  @override
  Widget build(BuildContext context) => ListView(children: [
        Stack(children: [
          const Positioned(
              left: 0, right: 0, top: 0, child: BlueWave(height: 307)),
          Padding(
            padding: const EdgeInsets.fromLTRB(gutter, 25, gutter, 22),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  heading('How can we help you?', size: 26),
                  const SizedBox(height: 10),
                  Text(store.displayAddress),
                  const SizedBox(height: 33),
                  for (final (topic, icon) in [
                    (reminderProblem, Icons.notifications_off_outlined),
                    (technicalProblem, Icons.error_outline),
                    (otherProblem, Icons.help_outline),
                  ])
                    Padding(
                        padding: const EdgeInsets.only(bottom: 12),
                        child: Panel(
                            padding: EdgeInsets.zero,
                            child: ArrowRow(topic,
                                leading: Icon(icon, size: 25),
                                onTap: () => onTopic(topic)))),
                ]),
          ),
        ]),
      ]);
}

class HelpTopicBody extends StatefulWidget {
  const HelpTopicBody(this.topic,
      {super.key, required this.store, required this.onReminders});
  final String topic;
  final CoachStore store;
  final VoidCallback onReminders;

  @override
  State<HelpTopicBody> createState() => _HelpTopicBodyState();
}

class _HelpTopicBodyState extends State<HelpTopicBody> {
  late final message =
      TextEditingController(text: widget.store.draftFor(widget.topic));
  bool saving = false;

  @override
  void dispose() {
    message.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(gutter),
        children: [
          Panel(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                heading(widget.topic),
                const SizedBox(height: 12),
                Text(widget.store.displayAddress),
                const SizedBox(height: 15),
                if (widget.topic == reminderProblem) ...[
                  const Text(
                      'Check that Android allows notifications, and that collection reminders are turned on.'),
                  TextLink('Edit Reminders', widget.onReminders),
                ],
                TextField(
                    controller: message,
                    minLines: 3,
                    maxLines: 6,
                    maxLength: 1500,
                    onChanged: (_) => setState(() {}),
                    decoration: const InputDecoration(
                        labelText: 'Describe the issue',
                        border: OutlineInputBorder(),
                        alignLabelWithHint: true)),
                const SizedBox(height: 14),
                PrimaryButton('Save draft',
                    saving || message.text.trim().isEmpty ? null : save),
                TextButton(
                    onPressed: message.text.trim().isEmpty
                        ? null
                        : () => shareText(context,
                            'Recycle Coach – ${widget.topic}\n\n${message.text.trim()}'),
                    child: const Text('Share draft')),
              ])),
        ],
      );

  Future<void> save() async {
    setState(() => saving = true);
    await widget.store.saveDraft(widget.topic, message.text.trim());
    if (!mounted) return;
    setState(() => saving = false);
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Draft saved on this device.')));
  }
}

const activityAges = ['3–5', '6–8', '9–12'];

const activityPacketUrls = [
  'https://cdn.recyclecoach.com/resources/kids-recycle-kit/2026_07/2026_07_14_3_5.pdf',
  'https://cdn.recyclecoach.com/resources/kids-recycle-kit/2026_07/2026_07_14_6_8.pdf',
  'https://cdn.recyclecoach.com/resources/kids-recycle-kit/2026_07/2026_07_14_9_12.pdf',
];

Future<void> openActivityPacket(BuildContext context, int index) async {
  try {
    await deviceChannel.invokeMethod<void>(
        'openActivityPacket', activityPacketUrls[index]);
  } on PlatformException catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(error.message ?? 'Could not open the activity packet.')));
  }
}

const articles = [
  (
    'Start composting at home',
    'Start by identifying the food scraps your collection program accepts. Keep a small collection '
        'container near your preparation area, empty it regularly, and rinse it after each use.'
  ),
  (
    'Keep recycling clean',
    'Empty containers before sorting them. Keep cardboard dry and clean, and look up anything you '
        'are unsure about in What Goes Where.'
  ),
  (
    'Give reusable items a second life',
    'Set aside clothing, toys, and household items that are still usable. Ask your local reuse '
        'organization what they accept before you drop anything off.'
  ),
];

class DiscoveryBody extends StatelessWidget {
  const DiscoveryBody(
      {super.key, required this.onActivity, required this.onArticle});
  final ValueChanged<int> onActivity;
  final ValueChanged<int> onArticle;

  @override
  Widget build(BuildContext context) => ListView(children: [
        Stack(children: [
          const Positioned(
              left: 0,
              right: 0,
              bottom: 0,
              child: BlueWave(height: 170, wavy: true)),
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 80, 12, 130),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  heading('The Discovery Zone', size: 25),
                  const SizedBox(height: 15),
                  const Text(
                      'We’ve been taught to recycle. Now it’s time to learn to recycle correctly. '
                      'Re-learn recycling basics and discover what affects your local recycling program.'),
                ]),
          ),
        ]),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 91, 12, 24),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
            heading('Recycling for kids!', align: TextAlign.center, size: 19),
            const SizedBox(height: 16),
            const Text(
                'Get your kids involved in reducing food waste through composting. '
                'Open a free printable packet with coloring pages, sorting games, '
                'word searches, and more.',
                textAlign: TextAlign.center),
            const SizedBox(height: 24),
            LayoutBuilder(
                builder: (context, constraints) => Wrap(
                        spacing: 9,
                        runSpacing: 9,
                        alignment: WrapAlignment.center,
                        children: [
                          for (final (index, age) in activityAges.indexed)
                            SizedBox(
                                width: constraints.maxWidth >= 330
                                    ? (constraints.maxWidth - 18) / 3
                                    : null,
                                child: OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: navy,
                                    minimumSize: const Size(96, 57),
                                    side: const BorderSide(
                                        color: navy, width: 1.4),
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 7, vertical: 10),
                                    shape: RoundedRectangleBorder(
                                        borderRadius: BorderRadius.circular(8)),
                                  ),
                                  onPressed: () => onActivity(index),
                                  child: Text('Ages $age'),
                                )),
                        ])),
            const SizedBox(height: 40),
            heading('Blog'),
            const SizedBox(height: 15),
            for (final (index, article) in articles.indexed)
              Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Panel(
                      padding: EdgeInsets.zero,
                      child: ArrowRow(article.$1,
                          leading: Icon(
                              [
                                Icons.eco_outlined,
                                Icons.recycling,
                                Icons.volunteer_activism_outlined
                              ][index],
                              color: blue),
                          onTap: () => onArticle(index)))),
          ]),
        ),
      ]);
}
