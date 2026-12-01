import 'package:flutter/foundation.dart';

import '../models/event_model.dart';
import '../models/event_registration_model.dart';
import '../services/event_service.dart';

class EventsController extends ChangeNotifier {
  EventsController._();

  static final EventsController instance = EventsController._();

  final EventService _service = EventService.instance;

  // Published events state
  List<ClubEvent> _events = [];
  bool _isLoadingEvents = false;
  String? _eventsError;
  String _searchQuery = '';

  // Event details state
  ClubEvent? _selectedEvent;
  bool _isLoadingDetails = false;
  String? _detailsError;

  // My registrations state
  List<EventRegistration> _myRegistrations = [];
  bool _isLoadingRegistrations = false;
  String? _registrationsError;

  // Mutation guard
  bool _isSubmitting = false;

  List<ClubEvent> get events {
    final q = _searchQuery.trim().toLowerCase();
    if (q.isEmpty) return List.unmodifiable(_events);
    return _events.where((e) {
      final desc = e.description?.toLowerCase() ?? '';
      return e.title.toLowerCase().contains(q) ||
          desc.contains(q) ||
          e.facilityName.toLowerCase().contains(q);
    }).toList();
  }

  bool get isLoadingEvents => _isLoadingEvents;
  String? get eventsError => _eventsError;
  String get searchQuery => _searchQuery;

  ClubEvent? get selectedEvent => _selectedEvent;
  bool get isLoadingDetails => _isLoadingDetails;
  String? get detailsError => _detailsError;

  List<EventRegistration> get myRegistrations =>
      List.unmodifiable(_myRegistrations);
  bool get isLoadingRegistrations => _isLoadingRegistrations;
  String? get registrationsError => _registrationsError;
  bool get isSubmitting => _isSubmitting;

  List<EventRegistration> getFilteredRegistrations(
    RegistrationStatus? status,
  ) {
    if (status == null) return myRegistrations;
    return _myRegistrations.where((r) => r.status == status).toList();
  }

  void setSearchQuery(String query) {
    if (_searchQuery == query) return;
    _searchQuery = query;
    notifyListeners();
  }

  Future<void> loadPublishedEvents() async {
    if (_isLoadingEvents) return;
    _isLoadingEvents = true;
    _eventsError = null;
    notifyListeners();

    try {
      _events = await _service.fetchPublishedEvents();
    } on EventServiceException catch (e) {
      _eventsError = e.message;
    } catch (_) {
      _eventsError = 'Unable to load events. Please try again.';
    } finally {
      _isLoadingEvents = false;
      notifyListeners();
    }
  }

  Future<void> loadEventDetails(int eventId) async {
    if (_isLoadingDetails) return;
    _isLoadingDetails = true;
    _detailsError = null;
    notifyListeners();

    try {
      _selectedEvent = await _service.fetchEventDetails(eventId);
    } on EventServiceException catch (e) {
      _detailsError = e.message;
    } catch (_) {
      _detailsError = 'Unable to load event details. Please try again.';
    } finally {
      _isLoadingDetails = false;
      notifyListeners();
    }
  }

  Future<void> loadMyRegistrations() async {
    if (_isLoadingRegistrations) return;
    _isLoadingRegistrations = true;
    _registrationsError = null;
    notifyListeners();

    try {
      _myRegistrations = await _service.fetchMyRegistrations();
    } on EventServiceException catch (e) {
      _registrationsError = e.message;
    } catch (_) {
      _registrationsError =
          'Unable to load your registrations. Please try again.';
    } finally {
      _isLoadingRegistrations = false;
      notifyListeners();
    }
  }

  /// Registers (or re-registers) for [eventId].
  /// Returns `null` on success, or a user-friendly error message.
  Future<String?> registerForEvent(int eventId) async {
    if (_isSubmitting) {
      return 'Registration is already in progress.';
    }

    _isSubmitting = true;
    notifyListeners();

    try {
      await _service.registerForEvent(eventId);

      // Refresh event details, published list, and user registrations.
      await Future.wait([
        _refreshEventDetailsSilently(eventId),
        _refreshEventsSilently(),
        _refreshRegistrationsSilently(),
      ]);

      return null;
    } on EventServiceException catch (e) {
      return e.message;
    } catch (_) {
      return 'Unable to register for this event. Please try again.';
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  /// Cancels [registrationId] via `cancel_my_event_registration(UUID)`.
  /// Returns `null` on success, or a user-friendly error message.
  Future<String?> cancelRegistration(
    String registrationId, {
    int? eventId,
  }) async {
    if (_isSubmitting) {
      return 'Please wait for the current action to finish.';
    }

    _isSubmitting = true;
    notifyListeners();

    try {
      await _service.cancelRegistration(registrationId);

      await Future.wait([
        if (eventId != null) _refreshEventDetailsSilently(eventId),
        _refreshEventsSilently(),
        _refreshRegistrationsSilently(),
      ]);

      return null;
    } on EventServiceException catch (e) {
      return e.message;
    } catch (_) {
      return 'Unable to cancel registration. Please try again.';
    } finally {
      _isSubmitting = false;
      notifyListeners();
    }
  }

  Future<void> _refreshEventDetailsSilently(int eventId) async {
    try {
      _selectedEvent = await _service.fetchEventDetails(eventId);
    } catch (_) {
      // Keep existing details if silent refresh fails
    }
  }

  Future<void> _refreshEventsSilently() async {
    try {
      _events = await _service.fetchPublishedEvents();
    } catch (_) {}
  }

  Future<void> _refreshRegistrationsSilently() async {
    try {
      _myRegistrations = await _service.fetchMyRegistrations();
    } catch (_) {}
  }

  void clearSessionState() {
    _events = [];
    _selectedEvent = null;
    _myRegistrations = [];
    _eventsError = null;
    _detailsError = null;
    _registrationsError = null;
    _searchQuery = '';
    notifyListeners();
  }
}
