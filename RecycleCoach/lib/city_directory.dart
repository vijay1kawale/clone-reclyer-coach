import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'data.dart';
import 'supabase_config.dart';

/// Searchable Indian Urban Local Bodies, sourced from India's LGD directory.
/// A bundled snapshot keeps city selection available when the network is down;
/// Supabase is the primary catalog when its public table is reachable.
class SupabaseCityDirectory implements CityDirectory {
  SupabaseCityDirectory._(this.client, this._cities);

  final SupabaseRestClient? client;
  final List<Municipality> _cities;

  static Future<SupabaseCityDirectory> load(
      SupabaseRestClient? client) async {
    final raw = await rootBundle
        .loadString('assets/data/india_urban_local_bodies.json');
    final records = jsonDecode(raw) as List<dynamic>;
    final cities = records
        .map((record) => Municipality.fromJson(
            Map<String, dynamic>.from(record as Map)))
        .where((city) => city.name.isNotEmpty && city.region.isNotEmpty)
        .toList()
      ..sort((left, right) => left.name.compareTo(right.name));
    return SupabaseCityDirectory._(client, cities);
  }

  @override
  List<Municipality> get preview => _cities.take(50).toList(growable: false);

  @override
  Future<List<Municipality>> search(String query, {int limit = 50}) async {
    final normalized = query.trim();
    final matches = <String, Municipality>{};

    if (client != null) {
      try {
        final rows = await client!.searchIndianMunicipalities(
            normalized, limit);
        for (final row in rows) {
          final city = Municipality.fromJson(row);
          matches[city.id] = city;
        }
      } catch (error) {
        debugPrint('Supabase city lookup failed; using the bundled directory: $error');
      }
    }

    final localMatches = findMunicipalities(_cities, normalized);
    for (final city in localMatches) {
      matches.putIfAbsent(city.id, () => city);
      if (matches.length >= limit) break;
    }
    return matches.values.take(limit).toList(growable: false);
  }

  @override
  Future<List<TransferStation>> transferStations(String municipalityId) async {
    if (client == null) return const [];
    try {
      final rows = await client!.fetchTransferStations(municipalityId);
      return rows.map(TransferStation.fromJson).toList(growable: false);
    } catch (error) {
      debugPrint('Supabase location lookup failed: $error');
      rethrow;
    }
  }
}
