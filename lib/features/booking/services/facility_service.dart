import 'dart:io';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/facility_model.dart';

class FacilityServiceException implements Exception {
  final String message;
  const FacilityServiceException(this.message);

  @override
  String toString() => message;
}

class FacilityService {
  FacilityService._();

  static final FacilityService instance = FacilityService._();

  static const String _bucket = 'facility-images';

  SupabaseClient get _client => Supabase.instance.client;

  void _ensureAuthenticated() {
    if (_client.auth.currentUser == null) {
      throw const FacilityServiceException(
        'Please log in to view club facilities.',
      );
    }
  }

  /// Resolves a public Storage URL for [imagePath] in `facility-images`.
  String? resolveImageUrl(String? imagePath) {
    if (imagePath == null) return null;
    final trimmed = imagePath.trim();
    if (trimmed.isEmpty) return null;
    if (trimmed.startsWith('http://') || trimmed.startsWith('https://')) {
      return trimmed;
    }
    try {
      return _client.storage.from(_bucket).getPublicUrl(trimmed);
    } catch (_) {
      return null;
    }
  }

  /// Fetches all active facilities ordered alphabetically.
  Future<List<Facility>> fetchActiveFacilities({String? searchQuery}) async {
    _ensureAuthenticated();
    try {
      var query = _client
          .from('facilities')
          .select(
            'id, name, description, image_path, opening_time, closing_time, '
            'slot_duration_minutes, price, is_active, created_at, updated_at',
          )
          .eq('is_active', true);

      final trimmed = searchQuery?.trim() ?? '';
      if (trimmed.isNotEmpty) {
        final escaped = trimmed.replaceAll(',', ' ');
        query = query.or('name.ilike.%$escaped%,description.ilike.%$escaped%');
      }

      final rows = await query.order('name', ascending: true);
      return (rows as List<dynamic>)
          .cast<Map<String, dynamic>>()
          .map(
            (row) => Facility.fromJson(
              row,
              imageUrl: resolveImageUrl(row['image_path'] as String?),
            ),
          )
          .toList();
    } on FacilityServiceException {
      rethrow;
    } on PostgrestException catch (e) {
      throw FacilityServiceException(_mapPostgrestError(e));
    } on SocketException {
      throw const FacilityServiceException(
        'No internet connection. Please check your network and try again.',
      );
    } catch (_) {
      throw const FacilityServiceException(
        'Unable to load facilities right now. Please try again.',
      );
    }
  }

  /// Fetches a single active facility by [facilityId].
  Future<Facility> fetchFacilityById(String facilityId) async {
    _ensureAuthenticated();
    final parsedId = int.tryParse(facilityId);
    if (parsedId == null) {
      throw const FacilityServiceException('Invalid facility ID.');
    }

    try {
      final row = await _client
          .from('facilities')
          .select(
            'id, name, description, image_path, opening_time, closing_time, '
            'slot_duration_minutes, price, is_active, created_at, updated_at',
          )
          .eq('id', parsedId)
          .eq('is_active', true)
          .maybeSingle();

      if (row == null) {
        throw const FacilityServiceException(
          'This facility is no longer available.',
        );
      }

      return Facility.fromJson(
        row,
        imageUrl: resolveImageUrl(row['image_path'] as String?),
      );
    } on FacilityServiceException {
      rethrow;
    } on PostgrestException catch (e) {
      throw FacilityServiceException(_mapPostgrestError(e));
    } on SocketException {
      throw const FacilityServiceException(
        'No internet connection. Please check your network and try again.',
      );
    } catch (_) {
      throw const FacilityServiceException(
        'Unable to load facility details. Please try again.',
      );
    }
  }

  String _mapPostgrestError(PostgrestException e) {
    final msg = e.message.toLowerCase();
    if (e.code == '42501' || msg.contains('permission denied')) {
      return 'You do not have permission to view facilities.';
    }
    return 'Could not load facilities. Please try again.';
  }
}
