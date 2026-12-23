import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/timezone.dart' as tz;

class Municipality {
  const Municipality({
    required this.id,
    required this.name,
    required this.region,
    required this.regionCode,
    this.country = 'India',
    this.countryCode = 'IN',
    this.timeZone = 'Asia/Kolkata',
  });

  final String id;
  final String name;
  final String region;
  final String regionCode;
  final String country;
  final String countryCode;
  final String timeZone;

  String get displayName => '$name, $region';
  String get fullName => '$name, $region, India';

  factory Municipality.fromJson(Map<String, dynamic> json) {
    final city = (json['city'] ?? json['name'] ?? '').toString().trim();
    final region =
        (json['region'] ?? json['state'] ?? '').toString().trim();
    final regionCode =
        (json['region_code'] ?? json['state_code'] ?? '').toString().trim();
    return Municipality(
      id: (json['id'] ?? 'lgd:${json['code'] ?? ''}').toString(),
      name: city,
      region: region,
      regionCode: regionCode,
      country: (json['country'] ?? 'India').toString(),
      countryCode: (json['country_code'] ?? 'IN').toString(),
      timeZone: (json['time_zone'] ?? 'Asia/Kolkata').toString(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'city': name,
        'region': region,
        'region_code': regionCode,
        'country': country,
        'country_code': countryCode,
        'time_zone': timeZone,
      };
}

abstract interface class CityDirectory {
  List<Municipality> get preview;
  Future<List<Municipality>> search(String query, {int limit = 50});
  Future<List<TransferStation>> transferStations(String municipalityId);
}

class TransferStation {
  const TransferStation({
    required this.slug,
    required this.name,
    required this.address,
    required this.acceptedStreams,
    this.postalCode,
    this.latitude,
    this.longitude,
  });

  final String slug;
  final String name;
  final String address;
  final String? postalCode;
  final List<String> acceptedStreams;
  final double? latitude;
  final double? longitude;

  factory TransferStation.fromJson(Map<String, dynamic> json) =>
      TransferStation(
        slug: json['slug'].toString(),
        name: json['name'].toString(),
        address: json['address'].toString(),
        postalCode: json['postal_code']?.toString(),
        acceptedStreams: List<String>.from(
            json['accepted_streams'] as List? ?? const []),
        latitude: (json['latitude'] as num?)?.toDouble(),
        longitude: (json['longitude'] as num?)?.toDouble(),
      );
}

class EmptyCityDirectory implements CityDirectory {
  const EmptyCityDirectory();

  @override
  List<Municipality> get preview => const [];

  @override
  Future<List<Municipality>> search(String query, {int limit = 50}) async =>
      const [];

  @override
  Future<List<TransferStation>> transferStations(String municipalityId) async =>
      const [];
}

String normalize(String value) =>
    value.trim().toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ');

List<Municipality> findMunicipalities(
    Iterable<Municipality> municipalities, String input) {
  final query = normalize(input).trim();
  if (query.isEmpty) return municipalities.take(50).toList();
  return municipalities
      .where((municipality) =>
          normalize(municipality.fullName).contains(query) ||
          normalize(municipality.name).contains(query))
      .take(50)
      .toList();
}

enum WasteStream {
  garbage('Garbage', Color(0xff151515), Icons.square, Icons.delete_outline),
  yard('Yard Waste', Color(0xffffa000), Icons.home, Icons.grass),
  organics('Organics', Color(0xff488c56), Icons.change_history,
      Icons.delete_outline),
  recycling('Recycling', Color(0xff1300f6), Icons.circle, Icons.delete_outline),
  holiday('Holiday', Color(0xffff181a), Icons.diamond, Icons.event),
  christmasTrees('Christmas Trees', Color(0xff488c56), Icons.park_outlined,
      Icons.park_outlined);

  const WasteStream(this.label, this.color, this.marker, this.bin);

  final String label;
  final Color color;
  final IconData marker;
  final IconData bin;
}

const pickupStreams = [
  WasteStream.recycling,
  WasteStream.garbage,
  WasteStream.organics,
  WasteStream.yard,
];

const reminderStreams = [
  WasteStream.organics,
  WasteStream.recycling,
  WasteStream.garbage,
  WasteStream.yard,
  WasteStream.holiday,
  WasteStream.christmasTrees,
];

const calendarLegendStreams = [
  WasteStream.garbage,
  WasteStream.yard,
  WasteStream.organics,
  WasteStream.recycling,
  WasteStream.holiday,
  WasteStream.christmasTrees,
];

DateTime dateOnly(DateTime date) =>
    DateTime.utc(date.year, date.month, date.day);

DateTime municipalityToday(Municipality municipality) =>
    dateOnly(tz.TZDateTime.now(tz.getLocation(municipality.timeZone)));

class CollectionDay {
  const CollectionDay(this.date, this.streams);

  final DateTime date;
  final List<WasteStream> streams;
}

CollectionDay collectionFor(DateTime date) {
  final day = dateOnly(date);
  return CollectionDay(day, const []);
}

List<CollectionDay> upcomingCollections(DateTime from, int count) {
  if (count <= 0) return const [];
  return const [];
}

List<CollectionDay> upcomingReminderDays(DateTime from, int count) {
  if (count <= 0) return const [];
  return const [];
}

class MaterialGuide {
  const MaterialGuide(
      this.title, this.aliases, this.destination, this.instructions,
      [this.stream,
      this.imageAsset,
      this.collectionGuidance =
          'Check the set-out instructions for your collection day.',
      this.depositNote = '']);

  final String title;
  final String aliases;
  final String destination;
  final String instructions;
  final WasteStream? stream;
  final String? imageAsset;
  final String collectionGuidance;
  final String depositNote;
}

const materials = [
  MaterialGuide(
      'Drinking Glasses',
      'glass cup goblet',
      'Garbage',
      'Wrap broken glass securely before placing it in the garbage.',
      WasteStream.garbage),
  MaterialGuide(
      'Glass Beverage Bottles',
      'glass bottle drink',
      'Recycling',
      'Empty bottles before recycling. Use the deposit return program for containers with a deposit.',
      WasteStream.recycling),
  MaterialGuide(
      'Glass Bottles and Jars',
      'glass jam jar container',
      'Recycling',
      'Glass bottles and jars from food and beverage products are accepted for recycling. '
          'Rinse clean and place them in the blue box for containers. Remove and recycle '
          'metal caps/lids separately. Dispose of plastic ones.',
      WasteStream.recycling,
      'assets/original/glass-bottles-detail.png',
      'Empty and rinse bottles and jars. Check your city or service provider for the '
          'accepted container and local sorting rules.',
      'Deposit-return programs differ by city. Check the local provider’s guidance.'),
  MaterialGuide('Eyeglasses', 'glasses spectacles', 'Reuse or donate',
      'Ask your optician or a reuse organization if they accept eyeglasses in good condition.'),
  MaterialGuide('Large Glass Items', 'glass mirror window', 'Special handling',
      'Check with your municipality for drop-off or bulky item instructions.'),
  MaterialGuide(
      'Plastic Tubs',
      'yoghurt tub plastic container',
      'Recycling',
      'Plastic food, beverage and cleaning containers with recycling numbers 1–7 on the '
          'bottom are accepted for recycling. Please rinse all containers. Dispose of '
          'small plastic and foil lids, caps, pumps and sprayers. Recycle tubs with their lid attached.',
      WasteStream.recycling,
      'assets/original/plastic-tubs-detail.png',
      'Empty and rinse the tub. Follow your local city or service provider’s sorting rules.',
      'Deposit-return programs differ by city. Check the local provider’s guidance.'),
  MaterialGuide('Pizza Boxes', 'pizza box cardboard', 'Sort by condition',
      'Separate clean cardboard from food-soiled portions. Check local instructions for the soiled pieces.'),
  MaterialGuide(
      'Cardboard Boxes',
      'paper shipping box carton',
      'Recycling',
      'Flatten clean boxes and remove packing material.',
      WasteStream.recycling),
  MaterialGuide('Aluminum Cans', 'aluminium soda drink tin can', 'Recycling',
      'Empty and rinse the can before recycling it.', WasteStream.recycling),
  MaterialGuide(
      'Plastic Beverage Bottles',
      'plastic water bottle soda',
      'Recycling',
      'Empty the bottle before placing it in the recycling bin.',
      WasteStream.recycling),
  MaterialGuide(
      'Newspapers',
      'paper newsprint',
      'Recycling',
      'Keep paper clean and dry. Remove any plastic wrapping.',
      WasteStream.recycling),
  MaterialGuide(
      'Food Scraps',
      'banana peel vegetable fruit leftovers',
      'Organics',
      'Use your organics bin for food scraps.',
      WasteStream.organics),
  MaterialGuide(
      'Leaves',
      'leaf yard trimmings garden',
      'Yard Waste',
      'Use an approved yard waste bag or container for collection.',
      WasteStream.yard),
  MaterialGuide('Diapers', 'nappies diaper', 'Check local rules',
      'Disposal rules vary. Check the municipality’s current instructions.'),
  MaterialGuide(
      'Batteries',
      'battery alkaline lithium rechargeable',
      'Drop-off',
      'Bring batteries to an approved collection site and check its acceptance instructions.'),
  MaterialGuide(
      'Electronics',
      'phone computer cable ewaste',
      'Electronics drop-off',
      'Take electronics to an approved collection location.'),
  MaterialGuide('Textiles', 'clothes clothing shoes fabric', 'Reuse or donate',
      'Wash and donate usable clothing or take it to a textile collection point.'),
];

List<MaterialGuide> findMaterials(String value) {
  final query = normalize(value).trim();
  if (query.isEmpty) return [];
  final terms = query.split(' ');
  return materials.where((material) {
    final search = normalize('${material.title} ${material.aliases}');
    return terms.every(search.contains);
  }).toList();
}

enum ReminderMode { all, custom }

class PickupReminders {
  const PickupReminders({
    this.enabled = true,
    this.mode,
    this.hours = 12,
    this.custom = const {},
  });

  factory PickupReminders.fromJson(Map<String, dynamic> data) =>
      PickupReminders(
        enabled: data['enabled'] as bool? ?? true,
        mode: switch (data['mode']) {
          'all' => ReminderMode.all,
          'custom' => ReminderMode.custom,
          _ => null,
        },
        hours: data['hours'] as int? ?? 12,
        custom: Map<String, int>.from(data['custom'] as Map? ?? const {}),
      );

  final bool enabled;
  final ReminderMode? mode;
  final int hours;
  final Map<String, int> custom;

  int? hoursFor(WasteStream stream) => switch (mode) {
        ReminderMode.all => hours,
        ReminderMode.custom => custom[stream.name],
        null => null,
      };

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'mode': mode?.name,
        'hours': hours,
        'custom': custom,
      };
}

class CoachStore extends ChangeNotifier {
  CoachStore(this.preferences,
      {this.cityDirectory = const EmptyCityDirectory()});

  final SharedPreferences preferences;
  final CityDirectory cityDirectory;
  Municipality? get municipality {
    final raw = preferences.getString('municipality');
    if (raw == null) return null;
    try {
      final city = Municipality.fromJson(
          jsonDecode(raw) as Map<String, dynamic>);
      return city.countryCode == 'IN' ? city : null;
    } on FormatException {
      return null;
    } on TypeError {
      return null;
    }
  }

  Municipality get selectedMunicipality => municipality ??
      (throw StateError('Select an Indian city before opening this screen.'));
  bool get isSetupComplete => municipality != null;
  String? get address => preferences.getString('address');
  String get displayAddress {
    final city = selectedMunicipality;
    final locality = address?.trim();
    return locality == null || locality.isEmpty
        ? city.displayName
        : '$locality, ${city.name}';
  }
  String displayAddressIf(Municipality? city, String locality) {
    final selected = city ?? municipality;
    if (selected == null) return 'No Indian city selected';
    return locality.trim().isEmpty
        ? selected.displayName
        : '${locality.trim()}, ${selected.name}';
  }
  int? get poll => preferences.getInt('poll');
  bool get needsNotificationIntro =>
      !(preferences.getBool('saw_notification_intro') ?? false);
  bool get hasUnread => [0, 1].any((index) => !isRead(index));
  bool isRead(int index) => preferences.getBool('read_$index') ?? false;
  bool notificationEnabled(String key) => preferences.getBool(key) ?? true;

  PickupReminders get reminders => PickupReminders.fromJson(
        jsonDecode(preferences.getString('reminders') ?? '{}')
            as Map<String, dynamic>,
      );

  Future<void> saveAddress(String value) async {
    final locality = value.trim();
    if (locality.isEmpty) {
      await preferences.remove('address');
    } else {
      await preferences.setString('address', locality);
    }
    notifyListeners();
  }

  Future<void> saveMunicipality(
      Municipality value, String? selectedAddress) async {
    if (value.countryCode != 'IN') {
      throw ArgumentError.value(value.countryCode, 'countryCode');
    }
    await preferences.setString('municipality', jsonEncode(value.toJson()));
    final locality = selectedAddress?.trim() ?? '';
    if (locality.isEmpty) {
      await preferences.remove('address');
    } else {
      await preferences.setString('address', locality);
    }
    notifyListeners();
  }

  Future<void> vote(int value) async {
    await preferences.setInt('poll', value);
    notifyListeners();
  }

  Future<void> setFlag(String key, bool enabled) async {
    await preferences.setBool(key, enabled);
    notifyListeners();
  }

  Future<void> saveReminders(PickupReminders value) async {
    await preferences.setString('reminders', jsonEncode(value.toJson()));
    notifyListeners();
  }

  Future<void> saveDraft(String topic, String message) async {
    final drafts = preferences.getStringList('support_drafts') ?? [];
    drafts.add(jsonEncode({
      'topic': topic,
      'message': message,
      if (address != null) 'address': displayAddress
    }));
    await preferences.setStringList('support_drafts', drafts);
    notifyListeners();
  }

  String? draftFor(String topic) {
    final drafts = preferences.getStringList('support_drafts') ?? [];
    for (final raw in drafts.reversed) {
      final draft = jsonDecode(raw) as Map<String, dynamic>;
      if (draft['topic'] == topic) return draft['message'] as String?;
    }
    return null;
  }
}
