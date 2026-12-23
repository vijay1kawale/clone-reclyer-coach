import 'dart:async';

import 'package:flutter/material.dart';

import 'data.dart';
import 'style.dart';

enum SetupStep { welcome, privacy, country, city, address, stage, request }

class SetupFlow extends StatefulWidget {
  const SetupFlow(
      {super.key,
      required this.store,
      this.start = SetupStep.welcome,
      this.onFinished});

  final CoachStore store;
  final SetupStep start;
  final VoidCallback? onFinished;

  @override
  State<SetupFlow> createState() => _SetupFlowState();
}

class _SetupFlowState extends State<SetupFlow> {
  late final List<SetupStep> history = [widget.start];
  final String country = 'India';
  Municipality? municipality;
  final cityQuery = TextEditingController();
  final addressQuery = TextEditingController();
  final requestName = TextEditingController();
  final List<Municipality> matches = [];
  Timer? citySearchTimer;
  int citySearchId = 0;
  var loadingCities = false;
  var accepted = false;
  var saving = false;

  @override
  void initState() {
    super.initState();
    municipality = widget.store.municipality;
    addressQuery.text = widget.store.address ?? '';
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && step == SetupStep.city) searchCities('');
    });
  }

  SetupStep get step => history.last;

  void go(SetupStep target) {
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => history.add(target));
  }

  void back() {
    FocusManager.instance.primaryFocus?.unfocus();
    if (history.length > 1) {
      setState(history.removeLast);
    } else {
      Navigator.of(context).maybePop();
    }
  }

  Future<void> finish() async {
    final selected = municipality;
    if (saving || selected == null) return;
    setState(() => saving = true);
    await widget.store.saveMunicipality(selected, addressQuery.text);
    if (mounted) widget.onFinished?.call();
  }

  void searchCities(String input) {
    citySearchTimer?.cancel();
    final current = ++citySearchId;
    setState(() => loadingCities = true);
    citySearchTimer = Timer(const Duration(milliseconds: 220), () async {
      final results = await widget.store.cityDirectory.search(input);
      if (!mounted || current != citySearchId) return;
      setState(() {
        matches
          ..clear()
          ..addAll(results);
        loadingCities = false;
      });
    });
  }

  @override
  void dispose() {
    citySearchTimer?.cancel();
    cityQuery.dispose();
    addressQuery.dispose();
    requestName.dispose();
    super.dispose();
  }

  Widget get content => switch (step) {
        SetupStep.country => countryPicker(),
        SetupStep.city => cityPicker(),
        SetupStep.address => addressPicker(),
        SetupStep.stage => stage(),
        SetupStep.request => request(),
        _ => const SizedBox.shrink(),
      };

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: history.length == 1,
      onPopInvokedWithResult: (popped, _) {
        if (!popped && history.length > 1) back();
      },
      child: Scaffold(
        backgroundColor: step == SetupStep.welcome ? Colors.white : pale,
        body: MediaQuery.removePadding(
          context: context,
          removeTop: true,
          child: SafeArea(
              child: step == SetupStep.welcome
                  ? welcome()
                  : Column(children: [
                      const SizedBox(height: 0),
                      CoachHeader(back: back),
                      Expanded(
                          child: step == SetupStep.privacy
                              ? privacy()
                              : ListView(
                                  key: ValueKey(step),
                                  keyboardDismissBehavior:
                                      ScrollViewKeyboardDismissBehavior.onDrag,
                                  padding: EdgeInsets.fromLTRB(
                                      step == SetupStep.address ? 35 : gutter,
                                      0,
                                      step == SetupStep.address ? 35 : gutter,
                                      24),
                                  children: [
                                    Panel(
                                      raised: false,
                                      padding: const EdgeInsets.fromLTRB(
                                          20, 51, 20, 54),
                                      child: content,
                                    ),
                                  ],
                                )),
                    ])),
        ),
      ),
    );
  }

  Widget welcome() => ListView(
        padding: const EdgeInsets.fromLTRB(20, 108, 20, 28),
        children: [
          Center(
            child: Image.asset(
              'assets/original/src_images_logo_rclogo.png',
              width: 68,
              height: 68,
              excludeFromSemantics: true,
            ),
          ),
          const SizedBox(height: 52),
          const Text(
              'Hello! Thanks for being a supporter of community and recycling!'),
          const SizedBox(height: 45),
          heading("Let's get started", size: 25, align: TextAlign.center),
          const SizedBox(height: 21),
          PrimaryButton('View your waste and recycling information',
              () => go(SetupStep.privacy)),
        ],
      );

  Widget privacy() => Padding(
        padding: const EdgeInsets.fromLTRB(20, 0, 20, 29),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(
              child: Panel(
                  child: Scrollbar(
                      child: ListView(children: [
            heading('Privacy Policy'),
            const SizedBox(height: 16),
            const Text(
                'Recycle Coach uses your selected municipality and collection address '
                'to display waste and recycling information.'),
            const SizedBox(height: 18),
            heading('Information stored on your device', size: 17),
            const SizedBox(height: 8),
            const Text(
                'The Indian city directory is read from Supabase. Your selected city, optional '
                'area, notification settings, activity progress, and support drafts are saved '
                'on this device. Your location is not uploaded. Android controls permission '
                'to show collection reminders.'),
            const SizedBox(height: 18),
            heading('Sharing and support', size: 17),
            const SizedBox(height: 8),
            const Text(
                'You can choose an app to share content or a support draft with. '
                'Clear Recycle Coach storage in Android Settings to remove locally saved data.'),
          ])))),
          CheckboxListTile(
            value: accepted,
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text('I have read and agree to the Privacy Policy.'),
            onChanged: (value) => setState(() => accepted = value ?? false),
          ),
          const SizedBox(height: 6),
          PrimaryButton(
              'I Agree', accepted ? () => go(SetupStep.country) : null),
        ]),
      );

  Widget countryPicker() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          heading('Select your Country', size: 25),
          const SizedBox(height: 24),
          Panel(
              padding: EdgeInsets.zero,
              child: ArrowRow(
                'India',
                leading: const Text('🇮🇳', style: TextStyle(fontSize: 29)),
                onTap: () {
                  cityQuery.clear();
                  searchCities('');
                  go(SetupStep.city);
                },
              )),
          const SizedBox(height: 9),
          const Text('City selection is limited to locations in India.'),
        ],
      );

  Widget cityPicker() {
    final hasQuery = cityQuery.text.trim().isNotEmpty;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      heading('Choose your Indian city'),
      const SizedBox(height: 15),
      const Text('Search Indian cities and urban local bodies.'),
      const SizedBox(height: 12),
      CoachField(
          controller: cityQuery,
          hint: 'Search a city or town in India',
          onChanged: (value) => searchCities(value)),
      const SizedBox(height: 15),
      for (final city in matches)
        TextLink(city.fullName, () {
          municipality = city;
          addressQuery.clear();
          go(SetupStep.address);
        }),
      if (loadingCities)
        const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Center(child: CircularProgressIndicator())),
      if (hasQuery && matches.isEmpty)
        const Padding(
            padding: EdgeInsets.symmetric(vertical: 12),
            child: Text('No matching Indian city found. Try another spelling.')),
      SizedBox(height: matches.isEmpty ? 234 : 184),
      if (hasQuery && matches.isEmpty)
        TextLink('My municipality is not listed.', () {
          requestName.text = cityQuery.text;
          go(SetupStep.request);
        }, alignment: Alignment.center),
    ]);
  }

  Widget addressPicker() {
    final selected = municipality;
    if (selected == null) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      heading('Your city is ${selected.name}', size: 23),
      const SizedBox(height: 12),
      Text(selected.fullName),
      const SizedBox(height: 22),
      const Text('Add an area or street if you want. This is optional.'),
      const SizedBox(height: 10),
      CoachField(
          controller: addressQuery,
          hint: 'Area or address (optional)',
          onChanged: (_) => setState(() {})),
      const SizedBox(height: 20),
      PrimaryButton('Continue', () => go(SetupStep.stage)),
      const SizedBox(height: 14),
      const Text(
          'Collection schedules and company locations will be shown when verified city data is added.'),
    ]);
  }

  Widget stage() =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        heading('Selected city', size: 17),
        const SizedBox(height: 10),
        heading(municipality?.displayName ?? 'India', size: 30),
        const SizedBox(height: 16),
        Text(widget.store.displayAddressIf(
            municipality, addressQuery.text.trim())),
        const SizedBox(height: 18),
        const Text(
            'Your city choice is saved on this device. Collection schedules and company locations will appear after verified service data is added.'),
        const SizedBox(height: 64),
        PrimaryButton('Continue', saving || municipality == null ? null : finish),
      ]);

  Widget request() =>
      Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        heading('My municipality is not listed'),
        const SizedBox(height: 13),
        const Text('India'),
        const SizedBox(height: 14),
        CoachField(
            controller: requestName,
            hint: 'Enter municipality',
            onChanged: (_) => setState(() {})),
        const SizedBox(height: 20),
        PrimaryButton(
            'Save request on this device',
            requestName.text.trim().isEmpty || saving
                ? null
                : () async {
                    setState(() => saving = true);
                    await widget.store.saveDraft('Municipality request',
                        '${requestName.text.trim()}, $country');
                    if (!mounted) return;
                    setState(() => saving = false);
                    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                        content: Text(
                            'Municipality request saved on this device.')));
                    back();
                  }),
      ]);
}
