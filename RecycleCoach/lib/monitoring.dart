import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:flutter_map_marker_cluster_2/flutter_map_marker_cluster.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:image_picker/image_picker.dart';
import 'package:latlong2/latlong.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'data.dart';
import 'style.dart';

const _green = Color(0xff219653);
const _greenDark = Color(0xff08783d);
const _unknownStatus = Color(0xff65727e);
const _mapStart = LatLng(22.5937, 78.9629); // Geographic centre of India.
const _deviceChannel = MethodChannel('com.eprbox.recyclecoach/device');

bool _isIndia(LatLng point) =>
    point.latitude >= 6.0 &&
    point.latitude <= 37.8 &&
    point.longitude >= 68.0 &&
    point.longitude <= 98.0;

// The source app receives this tenant-specific list from its monitoring
// service. These entries were freshly read from its on-device filter. A live
// Sensoneo connection should supply the authoritative list for each account.
const _monitoringCommodities = <String>[
  'All',
  'COMMUNAL',
  'PAPER',
  'PLASTIC',
  'GLASS',
  'FERROUS METAL',
  'BIO',
  'EWASTE (WEEE)',
  'CHARITY TEXTIL',
  'CHARITY BOOTS',
  'GLASS WHITE',
  'GLASS COLOURED',
  'BEVERAGE CARTONS',
  'MULTILAYER COMPOSITES',
  'HAZARDOUS WASTE',
  'MIXED RECYCLING',
  'GENERAL RUBBISH',
  'PAPER+BATTERIES',
  'MASTER',
  'LARGE EWASTE',
  'CANS',
  'RUBBER',
  'CARD BOARD',
  'LEATHER',
  'OTHER RECYCLABLE',
  'TEXTILES',
  'COMPOSITE',
  'General Waste',
  'GOLD',
  'PLATINUM',
  'SILVER',
  'BRONZ',
  'ZINC',
  'DRY WASTE',
  'OCC',
  'SINGLE STREAM',
  'ALUMINIUM',
  'PLASTIC GLASS ALUMINIUM',
  'ORGANIC WASTE',
  'FLOOD WATER',
  'LANDFILL',
  'RECYCLING',
  'MULTILAYER COMPOSITES+METAL',
  'STREET_CLEANING',
  'PAPER+COMPOSITES MULTICOUCHES',
  'PLASTIC+MULTILAYER COMPOSITES',
  'PLASTIC+METAL',
  'PLASTIC+METAL+MULTILAYER COMPOSITES',
  'OPENING BLOCKING',
  'OLD METAL',
  'PLASTIC, CAN, BEVERAGE',
  'TONER',
  'GLASS+METAL',
  'Wood',
  'PRODUCTION TRASH',
  'PET',
  'ALUMINIUM+TIN',
  'BIODEGRADABLE WASTE',
  'WASTE FROM ZZ',
  'MIXED WASTE',
  'PAPER AND CARDBOARD',
  'MIXED WASTE SPECIAL',
  'MIXED-WASTE',
  '20 03 01 - ZKO',
  '21 03 01 - ZKO',
  '20 02 01 - BRKO',
  '21 02 01 - BRKO',
  'MIXED PLASTICS',
  'Cardboard',
  'Metal',
  'KITCHEN WASTE',
  'COMMUNAL MIXED WASTE',
  'ANIMAL PRODUCTION',
  'E-WASTE AND METAL',
  'CLEANING',
  'CONSTRUCTION WASTE',
  'GASTRO - WASTE',
  'TETRAPACK',
  'MIXED WASTE TOWN',
  'MIXED WASTE COMMERCIAL',
  'MIXED WASTE CITIZEN',
  'INFECTIOUS WASTE',
  'UNSPECIFIED',
  'YELLOW OIL',
  'BIO_2',
  '99 99 99 UNKNOWN',
  'PLASTIC+VKM+METAL',
  'KBRO',
  'FEACES',
  'MSW',
  'MSW FL',
  'SRM',
  'General 01',
  'General 02',
  '24 03 01 - ZKO',
  'Iron Oxide Dust',
  'Route_1',
  'Route_2',
  'Route_3',
  'Route_4',
  'Route_5',
  'Route_8',
  'Route_9',
  'Route_10',
  'Route_11',
  'STD BY',
  'Recyclable',
  'Organic',
  'Non Recyclable',
  'Oil',
  'COFFEE GROUNDS',
  'MIXED GLASS',
  'SPECIAL REQUEST',
  'ELECTRONIC WASTE',
  'SCRAP METAL',
  'BATTERIEN',
  'TONER CARTIDGES',
  'FLUORESCENT TUBES',
];

class MonitoringMapPreferences {
  const MonitoringMapPreferences({
    this.showAdvancedInfo = true,
    this.showAllContainers = false,
    this.groupMarkers = true,
  });

  final bool showAdvancedInfo;
  final bool showAllContainers;
  final bool groupMarkers;

  MonitoringMapPreferences copyWith({
    bool? showAdvancedInfo,
    bool? showAllContainers,
    bool? groupMarkers,
  }) =>
      MonitoringMapPreferences(
        showAdvancedInfo: showAdvancedInfo ?? this.showAdvancedInfo,
        showAllContainers: showAllContainers ?? this.showAllContainers,
        groupMarkers: groupMarkers ?? this.groupMarkers,
      );
}

/// Public recycling locations from OpenStreetMap. Sensoneo sensor readings are
/// deliberately not represented here: Recycle Coach has no Sensoneo API feed.
class PublicBin {
  const PublicBin({
    required this.id,
    required this.point,
    required this.name,
    required this.tags,
    required this.kinds,
  });

  final String id;
  final LatLng point;
  final String name;
  final Map<String, dynamic> tags;
  final Set<String> kinds;

  String get typeLabel => kinds.isEmpty
      ? 'Public recycling point'
      : kinds.map(_kindLabel).join(' · ');
}

String _kindLabel(String value) => switch (value) {
      'recycling' => 'Recycling',
      'waste_basket' => 'Waste bin',
      'waste_disposal' => 'Waste disposal point',
      'glass' => 'Glass',
      'paper' => 'Paper',
      'plastic' => 'Plastic',
      'cans' => 'Cans',
      'metal' => 'Metal',
      'batteries' => 'Batteries',
      'clothes' => 'Clothing',
      'electronics' => 'Electronics',
      'organic' => 'Organics',
      _ =>
        value.isEmpty ? 'Other' : value[0].toUpperCase() + value.substring(1),
    };

String _overpassRegion(LatLng point) {
  final lat = point.latitude;
  final lon = point.longitude;
  if (lon <= -120 || (lon <= -35 && lat >= 16)) return 'api-na';
  if (lon <= -35 && lat < 16 && lon > -105) return 'api-ca';
  if (lon < -30) return 'api-sa';
  if (lon >= 110 && lat < -5) return 'api-oc';
  if (lon >= -25 && lon <= 50 && lat < 35) return 'api-af';
  if (lon > -30 && lon < 60 && lat >= 35) return 'api';
  return 'api-as';
}

Set<String> _recyclingKinds(Map<String, dynamic> tags) {
  final kinds = <String>{};
  for (final entry in tags.entries) {
    if (entry.key.startsWith('recycling:') &&
        entry.value.toString().toLowerCase() != 'no') {
      kinds.add(entry.key.substring('recycling:'.length));
    }
  }
  final waste = tags['waste']?.toString().toLowerCase() ?? '';
  for (final kind in [
    'glass',
    'paper',
    'plastic',
    'cans',
    'metal',
    'batteries',
    'clothes',
    'electronics',
    'organic',
  ]) {
    if (waste.contains(kind)) kinds.add(kind);
  }
  return kinds;
}

class MonitoringBody extends StatefulWidget {
  const MonitoringBody({
    super.key,
    required this.store,
    required this.onCalendar,
    required this.onReminders,
  });

  final CoachStore store;
  final VoidCallback onCalendar;
  final VoidCallback onReminders;

  @override
  State<MonitoringBody> createState() => _MonitoringBodyState();
}

class _MonitoringBodyState extends State<MonitoringBody> {
  final mapController = MapController();
  final searchController = TextEditingController();
  final http.Client client = http.Client();
  CoachStore get store => widget.store;
  List<PublicBin> bins = [];
  PublicBin? selected;
  LatLng center = _mapStart;
  bool loading = false;
  bool searching = false;
  bool locating = false;
  String? filter;
  String? loadMessage;
  int requestId = 0;
  Timer? reloadTimer;
  DateTime? lastGeocoderRequest;
  MonitoringMapPreferences mapPreferences = const MonitoringMapPreferences();

  @override
  void initState() {
    super.initState();
    unawaited(_initializeMap());
  }

  Future<void> _initializeMap() async {
    final preferences = await SharedPreferences.getInstance();
    if (!mounted) return;
    setState(() {
      mapPreferences = MonitoringMapPreferences(
        showAdvancedInfo:
            preferences.getBool('monitoring.showAdvancedInfo') ?? true,
        showAllContainers:
            preferences.getBool('monitoring.showAllContainers') ?? false,
        groupMarkers: preferences.getBool('monitoring.groupMarkers') ?? true,
      );
    });
    final city = store.municipality;
    if (city != null) {
      try {
        final response = await client.get(
          Uri.https('nominatim.openstreetmap.org', '/search', {
            'q': city.fullName,
            'format': 'jsonv2',
            'limit': '1',
            'countrycodes': 'in',
            'viewbox': '68.0,37.8,98.0,6.0',
            'bounded': '1',
          }),
          headers: const {'User-Agent': 'RecycleCoach/1.0 (Android app)'},
        ).timeout(const Duration(seconds: 15));
        if (response.statusCode == 200) {
          final results = jsonDecode(response.body) as List<dynamic>;
          if (results.isNotEmpty) {
            final first = results.first as Map<String, dynamic>;
            final candidate = LatLng(
              double.parse(first['lat'] as String),
              double.parse(first['lon'] as String),
            );
            if (_isIndia(candidate)) {
              center = candidate;
              mapController.move(center, 12);
            }
          }
        }
      } catch (error) {
        debugPrint('Could not locate selected Indian city on the map: $error');
      }
    }
    if (!mounted) return;
    await _loadNearby(center);
  }

  Future<void> _saveMapPreferences(MonitoringMapPreferences value) async {
    final showAllChanged =
        value.showAllContainers != mapPreferences.showAllContainers;
    setState(() {
      mapPreferences = value;
      selected = null;
    });
    final preferences = await SharedPreferences.getInstance();
    await preferences.setBool(
        'monitoring.showAdvancedInfo', value.showAdvancedInfo);
    await preferences.setBool(
        'monitoring.showAllContainers', value.showAllContainers);
    await preferences.setBool('monitoring.groupMarkers', value.groupMarkers);
    if (showAllChanged && mounted) await _loadNearby(center);
  }

  @override
  void dispose() {
    searchController.dispose();
    reloadTimer?.cancel();
    client.close();
    super.dispose();
  }

  Future<void> _loadNearby(LatLng at) async {
    if (!_isIndia(at)) {
      setState(() {
        bins = [];
        selected = null;
        loading = false;
        loadMessage = 'The map is limited to Indian locations.';
      });
      return;
    }
    final currentRequest = ++requestId;
    setState(() {
      loading = true;
      loadMessage = null;
      selected = null;
    });
    final radius = mapPreferences.showAllContainers ? 10000 : 2200;
    final resultLimit = mapPreferences.showAllContainers ? 500 : 80;
    final query = '[out:json][timeout:15];'
        '(nwr(around:$radius,${at.latitude},${at.longitude})'
        '["amenity"~"recycling|waste_disposal|waste_basket"];);'
        'out center tags $resultLimit;';
    final found = <PublicBin>[];
    String? publicMapError;
    try {
      final response = await client.get(
        Uri.https('ovp.dresel.systems', '/${_overpassRegion(at)}/interpreter',
            {'data': query}),
        headers: const {'User-Agent': 'RecycleCoach/1.0 (Android app)'},
      ).timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        throw HttpException(
            'Map data service returned ${response.statusCode}.');
      }
      final json = jsonDecode(response.body) as Map<String, dynamic>;
      final elements = json['elements'] as List<dynamic>? ?? const [];
      for (final raw in elements) {
        final element = raw as Map<String, dynamic>;
        final tags = Map<String, dynamic>.from(
            element['tags'] as Map? ?? const <String, dynamic>{});
        final pointData = element['center'] as Map<String, dynamic>? ?? element;
        final lat = (pointData['lat'] as num?)?.toDouble();
        final lon = (pointData['lon'] as num?)?.toDouble();
        if (lat == null || lon == null) continue;
        if (!_isIndia(LatLng(lat, lon))) continue;
        final kind = tags['amenity']?.toString() ?? 'recycling';
        final kinds = _recyclingKinds(tags);
        if (kind != 'recycling' && kinds.isEmpty) kinds.add(kind);
        found.add(PublicBin(
          id: '${element['type']}_${element['id']}',
          point: LatLng(lat, lon),
          name: (tags['name'] ?? tags['operator'])?.toString() ??
              (kind == 'waste_basket' ? 'Public waste bin' : 'Recycling point'),
          tags: tags,
          kinds: kinds,
        ));
      }
    } catch (error) {
      debugPrint('Could not load map points: $error');
      publicMapError =
          'Public map points could not be loaded. Check your connection and retry.';
    }
    await _appendCompanyLocations(
        currentRequest, at, found, radius, publicMapError);
  }

  Future<void> _appendCompanyLocations(int currentRequest, LatLng at,
      List<PublicBin> found, int radius, String? publicMapError) async {
    final combined = <String, PublicBin>{for (final bin in found) bin.id: bin};
    try {
      final city = store.municipality;
      if (city != null) {
        final stations = await store.cityDirectory.transferStations(city.id);
        const distance = Distance();
        for (final station in stations) {
          final lat = station.latitude;
          final lon = station.longitude;
          if (lat == null || lon == null) continue;
          final point = LatLng(lat, lon);
          if (!_isIndia(point) ||
              distance.as(LengthUnit.Meter, at, point) > radius) {
            continue;
          }
          combined['station_${station.slug}'] = PublicBin(
            id: 'station_${station.slug}',
            point: point,
            name: station.name,
            tags: {
              'source': 'Recycle Coach location directory',
              'accepted_streams': station.acceptedStreams.join(' '),
            },
            kinds: station.acceptedStreams.toSet(),
          );
        }
      }
    } catch (error) {
      debugPrint('Could not load company locations from Supabase: $error');
    }
    if (!mounted || currentRequest != requestId) return;
    final result = combined.values.toList(growable: false);
    setState(() {
      bins = result;
      loading = false;
      loadMessage = result.isNotEmpty
          ? null
          : publicMapError ??
              'No public recycling points or company locations are available near this area.';
    });
  }

  Future<void> _search() async {
    final query = searchController.text.trim();
    if (query.isEmpty || searching) return;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() => searching = true);
    try {
      final previous = lastGeocoderRequest;
      if (previous != null) {
        final wait =
            const Duration(seconds: 1) - DateTime.now().difference(previous);
        if (wait > Duration.zero) await Future<void>.delayed(wait);
      }
      lastGeocoderRequest = DateTime.now();
      final response = await client.get(
        Uri.https('nominatim.openstreetmap.org', '/search', {
          'q': query,
          'format': 'jsonv2',
          'limit': '1',
          'countrycodes': 'in',
          'viewbox': '68.0,37.8,98.0,6.0',
          'bounded': '1',
        }),
        headers: const {'User-Agent': 'RecycleCoach/1.0 (Android app)'},
      ).timeout(const Duration(seconds: 15));
      final results = jsonDecode(response.body) as List<dynamic>;
      if (response.statusCode != 200 || results.isEmpty) {
        throw const FormatException('No matching place was found.');
      }
      final first = results.first as Map<String, dynamic>;
      final destination = LatLng(
        double.parse(first['lat'] as String),
        double.parse(first['lon'] as String),
      );
      if (!_isIndia(destination)) {
        throw const FormatException('The result was outside India.');
      }
      center = destination;
      mapController.move(destination, 15);
      await _loadNearby(destination);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'Could not find that place. Try a nearby street or city.')));
      }
    } finally {
      if (mounted) setState(() => searching = false);
    }
  }

  Future<void> _currentLocation() async {
    if (locating) return;
    setState(() => locating = true);
    try {
      if (!await Geolocator.isLocationServiceEnabled()) {
        throw const _LocationMessage(
            'Turn on device location to show nearby bins.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw const _LocationMessage(
            'Allow location access to search around you.');
      }
      final position = await Geolocator.getCurrentPosition(
          locationSettings:
              const LocationSettings(accuracy: LocationAccuracy.high));
      center = LatLng(position.latitude, position.longitude);
      if (!_isIndia(center)) {
        throw const _LocationMessage(
            'This map currently supports locations within India.');
      }
      mapController.move(center, 15);
      setState(() => filter = null);
      await _loadNearby(center);
      if (mounted && bins.isNotEmpty) {
        const distance = Distance();
        final nearest = bins.reduce((left, right) =>
            distance.as(LengthUnit.Meter, center, left.point) <=
                    distance.as(LengthUnit.Meter, center, right.point)
                ? left
                : right);
        setState(() => selected = nearest);
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text(
                'Showing the nearest mapped public point. Live fill status is unavailable.')));
      }
    } on _LocationMessage catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(error.message)));
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Your current location could not be read.')));
      }
    } finally {
      if (mounted) setState(() => locating = false);
    }
  }

  List<PublicBin> get visibleBins => filter == null
      ? bins
      : bins.where((bin) => _matchesCommodity(bin, filter!)).toList();

  bool _matchesCommodity(PublicBin bin, String commodity) {
    final text = <String>[
      bin.name,
      bin.typeLabel,
      ...bin.kinds,
      ...bin.tags.entries.map((entry) => '${entry.key} ${entry.value}'),
    ].join(' ').toLowerCase();
    final normalizedCommodity =
        commodity.toLowerCase().replaceAll(RegExp(r'[^a-z0-9]+'), ' ').trim();
    final terms = switch (normalizedCommodity) {
      'communal' => ['communal', 'recycling', 'waste'],
      'paper batteries' => ['paper', 'batteries'],
      'ewaste weee' || 'large ewaste' => [
          'electronics',
          'e-waste',
          'ewaste',
          'weee'
        ],
      'glass white' || 'glass coloured' || 'mixed glass' => ['glass'],
      'ferrous metal' ||
      'cans' ||
      'aluminium' ||
      'gold' ||
      'platinum' ||
      'silver' ||
      'bronz' ||
      'zinc' ||
      'old metal' ||
      'scrap metal' =>
        ['metal', 'cans', 'aluminium', 'aluminum'],
      'bio' || 'organic waste' || 'organic' || 'biodegradable waste' => [
          'organic',
          'bio'
        ],
      'charity textil' || 'charity boots' || 'leather' || 'textiles' => [
          'clothes',
          'textile',
          'textil',
          'shoe',
          'leather'
        ],
      'beverage cartons' || 'plastic can beverage' => ['carton', 'beverage'],
      'multilayer composites' || 'composite' => ['composite', 'multilayer'],
      'hazardous waste' || 'infectious waste' => ['hazardous', 'infectious'],
      'mixed recycling' || 'single stream' || 'mixed waste' => [
          'mixed',
          'single stream'
        ],
      'general rubbish' || 'general waste' || 'landfill' => [
          'rubbish',
          'landfill',
          'general'
        ],
      'card board' || 'cardboard' || 'occ' || 'paper and cardboard' => [
          'cardboard',
          'paper',
          'occ'
        ],
      'other recyclable' || 'recyclable' => ['recyclable', 'other'],
      'dry waste' => ['dry waste', 'dry'],
      'flood water' => ['flood water', 'water'],
      'street cleaning' => ['street cleaning', 'street'],
      'batterien' => ['battery', 'batterien'],
      'toner cartidges' || 'toner' => ['toner'],
      'electronic waste' || 'e waste and metal' => [
          'electronics',
          'electronic',
          'e-waste'
        ],
      'pet' => ['pet', 'plastic'],
      _ => normalizedCommodity
          .split(RegExp(r'\s+'))
          .where((term) => term.length > 2 && !RegExp(r'^\d+$').hasMatch(term))
          .toList(),
    };
    return terms.isNotEmpty && terms.any(text.contains);
  }

  void _setCommodity(String commodity) {
    setState(() {
      filter = commodity == 'All' ? null : commodity;
      selected = null;
    });
  }

  void _openFilters() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => MonitoringFilterPage(
          selectedCommodity: filter ?? 'All',
          onCommodityChanged: _setCommodity,
        ),
      ),
    );
  }

  void _openMenu() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          const ListTile(
            leading: CircleAvatar(
                backgroundColor: _green,
                child: Icon(Icons.person, color: Colors.white)),
            title: Text('Not logged in',
                style: TextStyle(fontWeight: FontWeight.w700)),
            subtitle:
                Text('Public map features are available without an account.'),
          ),
          const Divider(height: 1),
          _menuRow(sheetContext, Icons.person_outline, 'Login', () {
            Navigator.push(
                context,
                MaterialPageRoute<void>(
                    builder: (_) => const MonitoringLoginPage()));
          }),
          _menuRow(sheetContext, Icons.qr_code_scanner, 'Find Bin', () {
            Navigator.push(context,
                MaterialPageRoute<void>(builder: (_) => const FindBinPage()));
          }),
          _menuRow(sheetContext, Icons.calendar_month_outlined,
              'Collection calendar', widget.onCalendar),
          _menuRow(sheetContext, Icons.notifications_outlined,
              'Pickup reminders', widget.onReminders),
          _menuRow(sheetContext, Icons.settings_outlined, 'Settings', () {
            Navigator.push(
                context,
                MaterialPageRoute<void>(
                    builder: (_) => MonitoringSettingsPage(
                          onReminders: widget.onReminders,
                          mapPreferences: mapPreferences,
                          onMapPreferencesChanged: _saveMapPreferences,
                        )));
          }),
          _menuRow(sheetContext, Icons.info_outline, 'About', () {
            Navigator.push(
                context,
                MaterialPageRoute<void>(
                    builder: (_) => const MonitoringAboutPage()));
          }),
          const SizedBox(height: 6),
        ]),
      ),
    );
  }

  Widget _menuRow(BuildContext sheetContext, IconData icon, String label,
          VoidCallback action) =>
      ListTile(
        leading: Icon(icon, color: _green),
        title: Text(label),
        onTap: () {
          Navigator.pop(sheetContext);
          action();
        },
      );

  void _showDetails(PublicBin bin) => setState(() => selected = bin);

  Future<void> _directions(PublicBin bin) async {
    try {
      await _deviceChannel.invokeMethod<void>(
          'openMap', '${bin.point.latitude},${bin.point.longitude}');
    } on PlatformException {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('A maps app is not available right now.')));
      }
    }
  }

  List<Marker> _markers() => [
        for (final bin in visibleBins)
          Marker(
            point: bin.point,
            width: 47,
            height: 58,
            child: Semantics(
              label: '${bin.typeLabel}: ${bin.name}',
              button: true,
              child: GestureDetector(
                onTap: () => _showDetails(bin),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Container(
                    width: 39,
                    height: 39,
                    decoration: BoxDecoration(
                      color: _unknownStatus,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 2.5),
                      boxShadow: const [
                        BoxShadow(
                            color: Colors.black26,
                            blurRadius: 5,
                            offset: Offset(0, 2))
                      ],
                    ),
                    child: const Icon(Icons.recycling,
                        color: Colors.white, size: 21),
                  ),
                  const Icon(Icons.arrow_drop_down,
                      color: _unknownStatus, size: 16),
                ]),
              ),
            ),
          ),
      ];

  @override
  Widget build(BuildContext context) => Stack(children: [
        Positioned.fill(
          child: FlutterMap(
            mapController: mapController,
            options: MapOptions(
              initialCenter: center,
              initialZoom: store.municipality == null ? 5 : 11,
              minZoom: 4,
              maxZoom: 19,
              cameraConstraint: CameraConstraint.contain(
                bounds: LatLngBounds(
                  const LatLng(6.0, 68.0),
                  const LatLng(37.8, 98.0),
                ),
              ),
              onPositionChanged: (position, hasGesture) {
                final movedCenter = position.center;
                if (!hasGesture) return;
                reloadTimer?.cancel();
                reloadTimer = Timer(const Duration(milliseconds: 850), () {
                  if (!mounted) return;
                  final movedMeters = const Distance()
                      .as(LengthUnit.Meter, center, movedCenter);
                  if (movedMeters > 650) {
                    center = movedCenter;
                    unawaited(_loadNearby(movedCenter));
                  }
                });
              },
              onTap: (_, __) => setState(() => selected = null),
            ),
            children: [
              TileLayer(
                urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                userAgentPackageName: 'com.eprbox.recyclecoach',
                maxNativeZoom: 19,
              ),
              if (mapPreferences.groupMarkers)
                MarkerClusterLayerWidget(
                  options: MarkerClusterLayerOptions(
                    maxClusterRadius: 58,
                    size: const Size(54, 54),
                    alignment: Alignment.center,
                    disableClusteringAtZoom: 16,
                    markers: _markers(),
                    builder: (context, clusteredMarkers) => Container(
                      decoration: BoxDecoration(
                        // Red, orange, and green indicate fill thresholds in
                        // Citizen. Community map points have no such reading,
                        // so keep the cluster status neutral instead of
                        // implying that its containers are full.
                        color: _unknownStatus,
                        shape: BoxShape.circle,
                        border: Border.all(color: Colors.white, width: 3),
                        boxShadow: const [
                          BoxShadow(
                              color: Colors.black26,
                              blurRadius: 5,
                              offset: Offset(0, 2))
                        ],
                      ),
                      alignment: Alignment.center,
                      child: Text(
                        clusteredMarkers.length > 999
                            ? '999+'
                            : '${clusteredMarkers.length}',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.w700),
                      ),
                    ),
                  ),
                )
              else
                MarkerLayer(markers: _markers()),
            ],
          ),
        ),
        Positioned(
          left: 0,
          right: 0,
          top: 0,
          child: Column(children: [
            Container(
              height: 46,
              color: _green,
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: const Row(children: [
                Icon(Icons.person_outline, size: 20, color: Color(0xffbfe5cc)),
                SizedBox(width: 9),
                Text('Not logged in',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w500)),
                Spacer(),
                Text('PUBLIC MAP',
                    style: TextStyle(
                        color: Colors.white70,
                        fontSize: 11,
                        letterSpacing: 1,
                        fontWeight: FontWeight.w700)),
              ]),
            ),
            Container(
              margin: const EdgeInsets.fromLTRB(15, 13, 15, 5),
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(28),
                  boxShadow: const [
                    BoxShadow(
                        color: Colors.black26,
                        blurRadius: 12,
                        offset: Offset(0, 3))
                  ]),
              child: Row(children: [
                IconButton(
                    tooltip: 'Menu',
                    onPressed: _openMenu,
                    icon: const Icon(Icons.menu, size: 26)),
                Expanded(
                  child: TextField(
                    controller: searchController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => unawaited(_search()),
                    decoration: InputDecoration(
                      hintText: 'Search city or address',
                      border: InputBorder.none,
                      isDense: true,
                      suffixIcon: searching
                          ? const Padding(
                              padding: EdgeInsets.all(14),
                              child: SizedBox(
                                  width: 17,
                                  height: 17,
                                  child: CircularProgressIndicator(
                                      strokeWidth: 2)))
                          : searchController.text.isEmpty
                              ? null
                              : IconButton(
                                  icon: const Icon(Icons.close),
                                  onPressed: () =>
                                      setState(searchController.clear)),
                    ),
                  ),
                ),
                IconButton(
                    tooltip: 'Search map',
                    onPressed: searching ? null : _search,
                    icon: const Icon(Icons.search, color: _green)),
                IconButton(
                    tooltip: 'Filter recycling points',
                    onPressed: _openFilters,
                    icon: Icon(Icons.filter_alt_outlined,
                        color: filter == null ? Colors.grey.shade700 : _green)),
              ]),
            ),
            const Padding(
              padding: EdgeInsets.only(left: 21, right: 21, bottom: 2),
              child: Align(
                alignment: Alignment.centerLeft,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.all(Radius.circular(16))),
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    child: Text('Public points · no live fill data',
                        style:
                            TextStyle(fontSize: 10, color: Color(0xff555555))),
                  ),
                ),
              ),
            ),
            if (filter != null)
              Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 18),
                  child: ActionChip(
                    avatar:
                        const Icon(Icons.recycling, size: 18, color: _green),
                    label: Text(filter!),
                    onPressed: () => setState(() => filter = null),
                    backgroundColor: Colors.white,
                  ),
                ),
              ),
          ]),
        ),
        Positioned(
            right: 17,
            bottom: selected == null ? 23 : 193,
            child: _mapControls()),
        Positioned(
            left: 10,
            bottom: selected == null ? 6 : 176,
            child: _attribution()),
        if (loading)
          Positioned(
            top: 140,
            left: 16,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  boxShadow: const [
                    BoxShadow(color: Colors.black12, blurRadius: 5)
                  ]),
              child: const Row(mainAxisSize: MainAxisSize.min, children: [
                SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: _green)),
                SizedBox(width: 8),
                Text('Loading public map points…',
                    style: TextStyle(fontSize: 12)),
              ]),
            ),
          ),
        if (!loading && loadMessage != null)
          Positioned(
            left: 16,
            right: 78,
            bottom: 12,
            child: Material(
              elevation: 3,
              borderRadius: BorderRadius.circular(14),
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(14, 12, 8, 12),
                child: Row(children: [
                  Expanded(
                      child: Text(loadMessage!,
                          style: const TextStyle(fontSize: 12))),
                  IconButton(
                      tooltip: 'Retry',
                      onPressed: () => unawaited(_loadNearby(center)),
                      icon: const Icon(Icons.refresh, color: _green)),
                ]),
              ),
            ),
          ),
        if (!loading && loadMessage == null && visibleBins.isEmpty)
          Positioned(
            left: 16,
            right: 78,
            bottom: 12,
            child: Material(
              elevation: 3,
              borderRadius: BorderRadius.circular(14),
              color: Colors.white,
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Text(
                  filter == null
                      ? 'No public recycling points were mapped near this area.'
                      : 'No mapped points for $filter nearby. Try another filter.',
                  style: const TextStyle(fontSize: 12),
                ),
              ),
            ),
          ),
        if (selected != null) _selectedCard(selected!),
      ]);

  Widget _mapControls() => Column(mainAxisSize: MainAxisSize.min, children: [
        _circleButton(Icons.add, 'Zoom in',
            () => mapController.move(center, mapController.camera.zoom + 1)),
        const SizedBox(height: 7),
        _circleButton(Icons.remove, 'Zoom out',
            () => mapController.move(center, mapController.camera.zoom - 1)),
        const SizedBox(height: 12),
        SizedBox(
          width: 56,
          height: 56,
          child: FloatingActionButton(
            heroTag: 'monitoring_location',
            backgroundColor: const Color(0xff05c85a),
            foregroundColor: Colors.black,
            elevation: 5,
            tooltip: 'Find the nearest mapped point near me',
            onPressed: locating ? null : _currentLocation,
            child: locating
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.black))
                : const Icon(Icons.my_location, size: 26),
          ),
        ),
      ]);

  Widget _circleButton(IconData icon, String label, VoidCallback action) =>
      Material(
        color: Colors.white,
        elevation: 3,
        shape: const CircleBorder(),
        child: IconButton(
            tooltip: label,
            onPressed: action,
            icon: Icon(icon, color: Colors.black87)),
      );

  Widget _attribution() => Material(
        color: Colors.white.withOpacity(.92),
        borderRadius: BorderRadius.circular(4),
        child: const Padding(
          padding: EdgeInsets.symmetric(horizontal: 6, vertical: 3),
          child: Text('© OpenStreetMap contributors',
              style: TextStyle(fontSize: 9, color: Color(0xff333333))),
        ),
      );

  Widget _selectedCard(PublicBin bin) => Positioned(
        left: 12,
        right: 12,
        bottom: 10,
        child: Material(
          elevation: 7,
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 12, 12),
            child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const CircleAvatar(
                        backgroundColor: Color(0xffe4f5e9),
                        child: Icon(Icons.recycling, color: _greenDark)),
                    const SizedBox(width: 11),
                    Expanded(
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                          Text(bin.name,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 17)),
                          const SizedBox(height: 2),
                          Text(bin.typeLabel,
                              style: const TextStyle(color: Colors.black54)),
                          if (mapPreferences.showAdvancedInfo &&
                              bin.tags['recycling_type'] != null)
                            Text('Collection: ${bin.tags['recycling_type']}',
                                style: const TextStyle(
                                    color: Colors.black54, fontSize: 12)),
                          if (mapPreferences.showAdvancedInfo &&
                              bin.tags['opening_hours'] != null)
                            Text('Hours: ${bin.tags['opening_hours']}',
                                style: const TextStyle(
                                    color: Colors.black54, fontSize: 12)),
                          if (mapPreferences.showAdvancedInfo &&
                              bin.tags['operator'] != null)
                            Text('Operator: ${bin.tags['operator']}',
                                style: const TextStyle(
                                    color: Colors.black54, fontSize: 12)),
                        ])),
                    IconButton(
                        tooltip: 'Close details',
                        onPressed: () => setState(() => selected = null),
                        icon: const Icon(Icons.close)),
                  ]),
                  const SizedBox(height: 8),
                  const Text(
                      'Live fill level and availability are not provided by OpenStreetMap.',
                      style: TextStyle(fontSize: 12, color: Color(0xff665100))),
                  const SizedBox(height: 6),
                  Row(children: [
                    Expanded(
                        child: OutlinedButton.icon(
                      onPressed: () => unawaited(_directions(bin)),
                      icon: const Icon(Icons.directions_outlined),
                      label: const Text('Directions'),
                    )),
                    const SizedBox(width: 10),
                    Expanded(
                        child: FilledButton.icon(
                      style: FilledButton.styleFrom(backgroundColor: _green),
                      onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute<void>(
                              builder: (_) => ReportIssueTypePage(bin: bin))),
                      icon: const Icon(Icons.report_outlined),
                      label: const Text('Report issue'),
                    )),
                  ]),
                ]),
          ),
        ),
      );
}

class _LocationMessage implements Exception {
  const _LocationMessage(this.message);
  final String message;
}

class FindBinPage extends StatefulWidget {
  const FindBinPage({super.key});

  @override
  State<FindBinPage> createState() => _FindBinPageState();
}

class _FindBinPageState extends State<FindBinPage> {
  final codeController = TextEditingController();
  bool searching = false;

  @override
  void dispose() {
    codeController.dispose();
    super.dispose();
  }

  Future<void> _scan() async {
    final code = await Navigator.push<String>(context,
        MaterialPageRoute<String>(builder: (_) => const BinCodeScannerPage()));
    if (code != null && mounted) {
      setState(() => codeController.text = code);
    }
  }

  Future<void> _lookup() async {
    final code = codeController.text.trim();
    if (code.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Enter a bin code or scan its QR code.')));
      return;
    }
    setState(() => searching = true);
    await Future<void>.delayed(const Duration(milliseconds: 250));
    if (!mounted) return;
    setState(() => searching = false);
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        icon: const Icon(Icons.cloud_off_outlined, color: _green),
        title: const Text('Bin lookup needs a service connection'),
        content: Text(
            'Code captured: $code\n\nThe original Citizen app looks up bin codes through Sensoneo. Recycle Coach is not connected to that private service, so this code was not sent and no bin details can be confirmed.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Close'))
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
            backgroundColor: _green,
            foregroundColor: Colors.white,
            title: const Text('Find Bin',
                style: TextStyle(fontWeight: FontWeight.w700))),
        backgroundColor: const Color(0xffeeeeee),
        body: Padding(
          padding: const EdgeInsets.fromLTRB(20, 30, 20, 20),
          child: Column(children: [
            TextField(
              controller: codeController,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => unawaited(_lookup()),
              decoration: InputDecoration(
                hintText: 'RFID code',
                filled: true,
                fillColor: Colors.white,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 19),
                border:
                    OutlineInputBorder(borderRadius: BorderRadius.circular(13)),
                suffixIcon: IconButton(
                    tooltip: 'Scan bin QR code',
                    onPressed: _scan,
                    icon: const Icon(Icons.qr_code_scanner, size: 27)),
              ),
            ),
            const SizedBox(height: 16),
            const Card(
                child: Padding(
              padding: EdgeInsets.all(16),
              child:
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Icon(Icons.info_outline, color: _greenDark),
                SizedBox(width: 10),
                Expanded(
                    child: Text(
                        'Scan the QR, barcode, or enter the printed number on a Sensoneo bin tag. A Sensoneo lookup connection is required to return live bin details.')),
              ]),
            )),
            const Spacer(),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton.icon(
                onPressed: searching ? null : _lookup,
                style: FilledButton.styleFrom(
                    backgroundColor: const Color(0xff3cae4d),
                    foregroundColor: Colors.black,
                    padding: const EdgeInsets.symmetric(
                        horizontal: 24, vertical: 16)),
                icon: searching
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2))
                    : const Icon(Icons.search),
                label: const Text('Search',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w700)),
              ),
            ),
          ]),
        ),
      );
}

class MonitoringFilterPage extends StatefulWidget {
  const MonitoringFilterPage({
    super.key,
    required this.selectedCommodity,
    required this.onCommodityChanged,
  });

  final String selectedCommodity;
  final ValueChanged<String> onCommodityChanged;

  @override
  State<MonitoringFilterPage> createState() => _MonitoringFilterPageState();
}

class _MonitoringFilterPageState extends State<MonitoringFilterPage> {
  late String selectedCommodity;

  @override
  void initState() {
    super.initState();
    selectedCommodity = widget.selectedCommodity;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Filter')),
        body: ListView(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 24),
          children: [
            Text('Commodity:', style: TextStyle(color: Colors.grey.shade700)),
            const SizedBox(height: 4),
            DropdownButtonFormField<String>(
              value: selectedCommodity,
              isExpanded: true,
              decoration: const InputDecoration(
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 12, vertical: 12),
              ),
              items: [
                for (final commodity in _monitoringCommodities)
                  DropdownMenuItem(value: commodity, child: Text(commodity)),
              ],
              onChanged: (value) {
                if (value == null) return;
                setState(() => selectedCommodity = value);
                widget.onCommodityChanged(value);
              },
            ),
            const SizedBox(height: 16),
            const CheckboxListTile(
              contentPadding: EdgeInsets.zero,
              value: false,
              onChanged: null,
              title: Text('Hide full containers'),
              subtitle: Text(
                  'Requires live container fill data from the monitoring service.'),
              controlAffinity: ListTileControlAffinity.trailing,
            ),
            Align(
              alignment: Alignment.centerRight,
              child: FilledButton(
                onPressed: () {
                  setState(() => selectedCommodity = 'All');
                  widget.onCommodityChanged('All');
                },
                child: const Text('RESET FILTER'),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
                'The source app receives its commodity list and full-container status from Sensoneo. Public map points in this demo do not provide fill levels.'),
          ],
        ),
      );
}

class BinCodeScannerPage extends StatefulWidget {
  const BinCodeScannerPage({super.key});

  @override
  State<BinCodeScannerPage> createState() => _BinCodeScannerPageState();
}

class _BinCodeScannerPageState extends State<BinCodeScannerPage> {
  bool returned = false;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Scan bin code')),
        body: Stack(children: [
          MobileScanner(
            onDetect: (capture) {
              if (returned) return;
              final code = capture.barcodes
                  .map((barcode) => barcode.rawValue)
                  .whereType<String>()
                  .firstOrNull;
              if (code == null) return;
              returned = true;
              Navigator.pop(context, code);
            },
          ),
          Center(
            child: Container(
              width: 255,
              height: 190,
              decoration: BoxDecoration(
                  border: Border.all(color: Colors.white, width: 3),
                  borderRadius: BorderRadius.circular(18)),
            ),
          ),
          const Positioned(
            left: 24,
            right: 24,
            bottom: 34,
            child: Text('Place the QR code or barcode inside the frame.',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    shadows: [Shadow(color: Colors.black, blurRadius: 6)])),
          ),
        ]),
      );
}

class MonitoringLoginPage extends StatelessWidget {
  const MonitoringLoginPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Login')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          const CircleAvatar(
              radius: 34,
              backgroundColor: Color(0xffe4f5e9),
              child: Icon(Icons.person_outline, color: _green, size: 38)),
          const SizedBox(height: 18),
          heading('Sensoneo account'),
          const SizedBox(height: 12),
          const Text(
              'In Citizen, signed-in users can access additional bin details and service requests. The authentication service is not connected to this Recycle Coach demo, so sign-in is unavailable.'),
          const SizedBox(height: 20),
          const Card(
              child: ListTile(
            leading: Icon(Icons.cloud_off_outlined, color: _green),
            title: Text('Account service not configured'),
            subtitle:
                Text('No password or account details are requested or sent.'),
          )),
        ]),
      );
}

class MonitoringSettingsPage extends StatefulWidget {
  const MonitoringSettingsPage({
    super.key,
    required this.onReminders,
    required this.mapPreferences,
    required this.onMapPreferencesChanged,
  });

  final VoidCallback onReminders;
  final MonitoringMapPreferences mapPreferences;
  final ValueChanged<MonitoringMapPreferences> onMapPreferencesChanged;

  @override
  State<MonitoringSettingsPage> createState() => _MonitoringSettingsPageState();
}

class _MonitoringSettingsPageState extends State<MonitoringSettingsPage> {
  bool locationAllowed = false;
  late MonitoringMapPreferences mapPreferences;

  @override
  void initState() {
    super.initState();
    mapPreferences = widget.mapPreferences;
    unawaited(_readLocation());
  }

  void _updateMapPreferences(MonitoringMapPreferences value) {
    setState(() => mapPreferences = value);
    widget.onMapPreferencesChanged(value);
  }

  Future<void> _readLocation() async {
    final permission = await Geolocator.checkPermission();
    if (mounted) {
      setState(() => locationAllowed =
          permission == LocationPermission.always ||
              permission == LocationPermission.whileInUse);
    }
  }

  Future<void> _openLocationSettings() async {
    await Geolocator.openAppSettings();
    await _readLocation();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('Settings')),
        body: ListView(padding: const EdgeInsets.all(16), children: [
          heading('Map and nearby bins'),
          const SizedBox(height: 10),
          Card(
              child: ListTile(
            leading: const Icon(Icons.location_on_outlined, color: _green),
            title: const Text('Device location'),
            subtitle: Text(locationAllowed
                ? 'Allowed; use the location button on the map.'
                : 'Not allowed; the map stays on the selected city.'),
            trailing: const Icon(Icons.open_in_new),
            onTap: _openLocationSettings,
          )),
          const SizedBox(height: 18),
          heading('Map options'),
          const SizedBox(height: 10),
          Card(
            child: Column(children: [
              SwitchListTile(
                secondary: const Icon(Icons.info_outline, color: _green),
                title: const Text('Show Advanced Information'),
                value: mapPreferences.showAdvancedInfo,
                onChanged: (value) => _updateMapPreferences(
                    mapPreferences.copyWith(showAdvancedInfo: value)),
              ),
              const Divider(height: 1),
              SwitchListTile(
                secondary: const Icon(Icons.location_searching, color: _green),
                title: const Text('Show All Containers on Map'),
                subtitle: const Text(
                    'Loads more community-mapped public points. These are not confirmed monitored bins.'),
                value: mapPreferences.showAllContainers,
                onChanged: (value) => _updateMapPreferences(
                    mapPreferences.copyWith(showAllContainers: value)),
              ),
              const Divider(height: 1),
              SwitchListTile(
                secondary: const Icon(Icons.hub_outlined, color: _green),
                title: const Text('Group Markers on a Map'),
                value: mapPreferences.groupMarkers,
                onChanged: (value) => _updateMapPreferences(
                    mapPreferences.copyWith(groupMarkers: value)),
              ),
            ]),
          ),
          const Card(
              child: ListTile(
            leading: Icon(Icons.map_outlined, color: _green),
            title: Text('Map and public points'),
            subtitle: Text(
                'OpenStreetMap tiles and public recycling point data. Live Sensoneo fill-level data is not connected.'),
          )),
          const SizedBox(height: 22),
          heading('Recycle Coach'),
          Card(
              child: ListTile(
            leading: const Icon(Icons.notifications_outlined, color: _green),
            title: const Text('Collection reminders'),
            subtitle:
                const Text('Manage your existing pickup reminder schedule.'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.of(context).pop();
              widget.onReminders();
            },
          )),
        ]),
      );
}

class MonitoringAboutPage extends StatelessWidget {
  const MonitoringAboutPage({super.key});

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(title: const Text('About')),
        body: ListView(padding: const EdgeInsets.all(20), children: [
          heading('Smart waste monitoring'),
          const SizedBox(height: 12),
          const Text(
              'The Citizen reference app is a Sensoneo service for finding monitored bins, viewing fill levels, getting directions, and reporting bin issues.'),
          const SizedBox(height: 14),
          const Text(
              'This Recycle Coach demo shows public recycling locations from OpenStreetMap. Sensoneo sensor readings, account sign-in, RFID lookup, and submitted issue reports require Sensoneo service access and are not simulated.'),
          const SizedBox(height: 18),
          const Text(
              'Map searches are sent to OpenStreetMap Nominatim. The map requests public points around its visible center; when you choose your location, your coordinates are used for that nearby search.'),
          const SizedBox(height: 18),
          const Text(
              'Map data © OpenStreetMap contributors. Map data is available under the Open Database License.'),
        ]),
      );
}

const _reportIssueTypes = <String>[
  'Bin damaged',
  'Bin inaccessible',
  'Bin site polluted',
  'Sack damaged',
  'Bin lid damaged',
  'Bin full',
  'Other problem',
];

class ReportIssueTypePage extends StatelessWidget {
  const ReportIssueTypePage({super.key, required this.bin});

  final PublicBin bin;

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Report & Maintenance'),
          backgroundColor: _green,
          foregroundColor: Colors.white,
        ),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text('Status report',
                style: TextStyle(
                    color: Colors.grey.shade600,
                    fontWeight: FontWeight.w700,
                    fontSize: 17)),
            const SizedBox(height: 12),
            GridView.count(
              crossAxisCount: 2,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              crossAxisSpacing: 12,
              mainAxisSpacing: 12,
              childAspectRatio: 2.0,
              children: [
                for (final issue in _reportIssueTypes)
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.black87,
                      side: const BorderSide(color: Color(0xffcccccc)),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(19)),
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                    ),
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute<void>(
                        builder: (_) => ReportBinPage(
                          bin: bin,
                          initialIssue: issue,
                        ),
                      ),
                    ),
                    child: Text(issue),
                  ),
              ],
            ),
          ],
        ),
      );
}

class ReportBinPage extends StatefulWidget {
  const ReportBinPage({
    super.key,
    required this.bin,
    required this.initialIssue,
  });

  final PublicBin bin;
  final String initialIssue;

  @override
  State<ReportBinPage> createState() => _ReportBinPageState();
}

class _ReportBinPageState extends State<ReportBinPage> {
  final notes = TextEditingController();
  final rfid = TextEditingController();
  final picker = ImagePicker();
  late String issue;
  XFile? photo;
  bool saving = false;

  @override
  void initState() {
    super.initState();
    issue = widget.initialIssue;
  }

  @override
  void dispose() {
    notes.dispose();
    rfid.dispose();
    super.dispose();
  }

  Future<void> _pickPhoto(ImageSource source) async {
    try {
      final image = await picker.pickImage(
        source: source,
        imageQuality: 78,
        maxWidth: 1600,
      );
      if (mounted && image != null) setState(() => photo = image);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('The image could not be opened.')));
      }
    }
  }

  Future<void> _addPhoto() async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      showDragHandle: true,
      builder: (context) => SafeArea(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          ListTile(
            leading: const Icon(Icons.camera_alt_outlined, color: _green),
            title: const Text('Take a photo'),
            onTap: () => Navigator.pop(context, ImageSource.camera),
          ),
          ListTile(
            leading: const Icon(Icons.photo_library_outlined, color: _green),
            title: const Text('Choose from gallery'),
            onTap: () => Navigator.pop(context, ImageSource.gallery),
          ),
        ]),
      ),
    );
    if (source != null) await _pickPhoto(source);
  }

  Future<void> _scanRfid() async {
    final code = await Navigator.push<String>(
      context,
      MaterialPageRoute<String>(builder: (_) => const BinCodeScannerPage()),
    );
    if (code != null && mounted) setState(() => rfid.text = code);
  }

  Future<String?> _keepPhotoWithDraft() async {
    final selectedPhoto = photo;
    if (selectedPhoto == null) return null;
    final directory = await getApplicationDocumentsDirectory();
    final extension = selectedPhoto.name.contains('.')
        ? selectedPhoto.name.split('.').last
        : 'jpg';
    final savedPhoto = File(
        '${directory.path}${Platform.pathSeparator}monitoring_report_${DateTime.now().microsecondsSinceEpoch}.$extension');
    await savedPhoto.writeAsBytes(await selectedPhoto.readAsBytes(),
        flush: true);
    return savedPhoto.path;
  }

  Future<void> _saveDraft() async {
    if (saving) return;
    setState(() => saving = true);
    try {
      final photoPath = await _keepPhotoWithDraft();
      final prefs = await SharedPreferences.getInstance();
      final drafts = prefs.getStringList('monitoring_issue_drafts') ?? [];
      drafts.add(jsonEncode({
        'binId': widget.bin.id,
        'binName': widget.bin.name,
        'latitude': widget.bin.point.latitude,
        'longitude': widget.bin.point.longitude,
        'issue': issue,
        'rfid': rfid.text.trim(),
        'notes': notes.text.trim(),
        'photoPath': photoPath,
        'createdAt': DateTime.now().toIso8601String(),
        'sent': false,
      }));
      await prefs.setStringList('monitoring_issue_drafts', drafts);
      if (!mounted) return;
      await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
          icon: const Icon(Icons.save_outlined, color: _green),
          title: const Text('Draft saved on this phone'),
          content: const Text(
              'This report has not been sent. A Sensoneo reporting connection is required to notify the city.'),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Done'))
          ],
        ),
      );
      if (mounted) Navigator.pop(context);
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Could not save the report draft on this phone.')));
      }
    } finally {
      if (mounted) setState(() => saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          title: const Text('Report problem'),
          backgroundColor: _green,
          foregroundColor: Colors.white,
        ),
        body: ListView(padding: const EdgeInsets.all(18), children: [
          Card(
            child: ListTile(
              leading: const Icon(Icons.location_on_outlined, color: _green),
              title: Text(widget.bin.name),
              subtitle: Text(
                  '${widget.bin.typeLabel}\nlat=${widget.bin.point.latitude.toStringAsFixed(5)}, lon=${widget.bin.point.longitude.toStringAsFixed(5)}'),
            ),
          ),
          const SizedBox(height: 16),
          Text('Issue: $issue',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          const SizedBox(height: 12),
          TextField(
            controller: rfid,
            textInputAction: TextInputAction.next,
            decoration: InputDecoration(
              labelText: 'RFID code (optional)',
              border: const OutlineInputBorder(),
              suffixIcon: IconButton(
                tooltip: 'Scan QR code or barcode',
                onPressed: _scanRfid,
                icon: const Icon(Icons.qr_code_scanner),
              ),
            ),
          ),
          const SizedBox(height: 15),
          TextField(
            controller: notes,
            minLines: 3,
            maxLines: 5,
            maxLength: 500,
            decoration: const InputDecoration(
                labelText: 'Description',
                border: OutlineInputBorder(),
                alignLabelWithHint: true),
          ),
          const SizedBox(height: 6),
          OutlinedButton.icon(
            onPressed: _addPhoto,
            icon: const Icon(Icons.add_photo_alternate_outlined),
            label: Text(photo == null ? 'Add image' : 'Change image'),
          ),
          if (photo != null) ...[
            const SizedBox(height: 10),
            ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.file(File(photo!.path),
                    height: 190, fit: BoxFit.cover)),
            TextButton.icon(
              onPressed: () => setState(() => photo = null),
              icon: const Icon(Icons.delete_outline),
              label: const Text('Remove image'),
            ),
          ],
          const SizedBox(height: 15),
          const Text(
              'The report is stored only on this device until a city/Sensoneo reporting service is connected.',
              style: TextStyle(fontSize: 12, color: Colors.black54)),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: saving ? null : _saveDraft,
            style: FilledButton.styleFrom(backgroundColor: _green),
            icon: saving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                        strokeWidth: 2, color: Colors.white))
                : const Icon(Icons.save_outlined),
            label: const Text('Save report draft'),
          ),
        ]),
      );
}
