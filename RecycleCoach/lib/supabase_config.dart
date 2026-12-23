import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

// This is a Supabase publishable key. It is intended for client apps; table
// access is protected by the database grants and row-level security policies.
const supabaseUrl = 'https://asisbvayufebiywcwrjn.supabase.co';
const supabasePublishableKey =
    'sb_publishable_SDlGgIUXXiZBUmxOzo4gWw_4BKPnqdH';

class SupabaseRestClient {
  SupabaseRestClient({http.Client? client}) : _client = client ?? http.Client();

  final http.Client _client;

  Future<List<Map<String, dynamic>>> searchIndianMunicipalities(
      String query, int limit) async {
    final safeQuery = query.trim().replaceAll(RegExp(r'[^A-Za-z0-9\s.\-]'), '');
    final parameters = <String, String>{
      'select': 'id,city,region,region_code,country,country_code,time_zone',
      'country_code': 'eq.IN',
      'order': 'city.asc',
      'limit': '$limit',
      if (safeQuery.isNotEmpty) 'city': 'ilike.*$safeQuery*',
    };
    final projectHost = Uri.parse(supabaseUrl).host;
    final response = await _client.get(
      Uri.https(projectHost, '/rest/v1/recycle_coach_municipalities',
          parameters),
      headers: {
        'apikey': supabasePublishableKey,
        'Authorization': 'Bearer $supabasePublishableKey',
        'Accept': 'application/json',
      },
    ).timeout(const Duration(seconds: 12));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException(
          'Supabase city query returned ${response.statusCode}.');
    }
    final rows = jsonDecode(response.body) as List<dynamic>;
    return rows
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList(growable: false);
  }

  Future<List<Map<String, dynamic>>> fetchTransferStations(
      String municipalityId) async {
    final response = await _client.get(
      Uri.https(Uri.parse(supabaseUrl).host,
          '/rest/v1/recycle_coach_transfer_stations', {
        'select':
            'slug,name,address,postal_code,accepted_streams,latitude,longitude',
        'municipality_id': 'eq.$municipalityId',
        'is_active': 'eq.true',
        'order': 'name.asc',
        'limit': '100',
      }),
      headers: {
        'apikey': supabasePublishableKey,
        'Authorization': 'Bearer $supabasePublishableKey',
        'Accept': 'application/json',
      },
    ).timeout(const Duration(seconds: 12));
    if (response.statusCode < 200 || response.statusCode >= 300) {
      throw HttpException(
          'Supabase location query returned ${response.statusCode}.');
    }
    final rows = jsonDecode(response.body) as List<dynamic>;
    return rows
        .map((row) => Map<String, dynamic>.from(row as Map))
        .toList(growable: false);
  }
}

SupabaseRestClient initializeSupabase() => SupabaseRestClient();
