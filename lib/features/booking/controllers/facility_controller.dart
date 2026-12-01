import 'package:flutter/foundation.dart';

import '../models/facility_model.dart';
import '../services/facility_service.dart';

class FacilityController extends ChangeNotifier {
  FacilityController._();

  static final FacilityController instance = FacilityController._();

  final FacilityService _service = FacilityService.instance;

  List<Facility> _facilities = [];
  Facility? _selectedFacility;
  bool _isLoading = false;
  bool _isLoadingDetails = false;
  String? _errorMessage;
  String? _detailsError;
  String _searchQuery = '';

  List<Facility> get facilities {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return List.unmodifiable(_facilities);
    return _facilities.where((f) {
      final desc = f.description?.toLowerCase() ?? '';
      return f.name.toLowerCase().contains(q) || desc.contains(q);
    }).toList();
  }

  Facility? get selectedFacility => _selectedFacility;
  bool get isLoading => _isLoading;
  bool get isLoadingDetails => _isLoadingDetails;
  String? get errorMessage => _errorMessage;
  String? get detailsError => _detailsError;
  String get searchQuery => _searchQuery;

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  Future<void> loadFacilities() async {
    if (_isLoading) return;
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      _facilities = await _service.fetchActiveFacilities();
    } on FacilityServiceException catch (e) {
      _errorMessage = e.message;
    } catch (_) {
      _errorMessage = 'Failed to load facilities. Please try again.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> loadFacilityDetails(String facilityId) async {
    if (_isLoadingDetails) return;
    _isLoadingDetails = true;
    _detailsError = null;
    notifyListeners();

    try {
      _selectedFacility = await _service.fetchFacilityById(facilityId);
    } on FacilityServiceException catch (e) {
      _detailsError = e.message;
    } catch (_) {
      _detailsError = 'Failed to load facility details. Please try again.';
    } finally {
      _isLoadingDetails = false;
      notifyListeners();
    }
  }

  void clearSessionState() {
    _facilities = [];
    _selectedFacility = null;
    _errorMessage = null;
    _detailsError = null;
    _searchQuery = '';
    notifyListeners();
  }
}
