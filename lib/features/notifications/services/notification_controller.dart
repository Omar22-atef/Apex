import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/notification_model.dart';
import 'notification_service.dart';

/// In-app notifications of the logged-in member (newest first).
///
/// The database creates notifications automatically (payment received,
/// membership renewed, booking confirmed, refund, expiry reminder).
/// Call [load] to refresh the list.
class NotificationController extends ChangeNotifier {
  NotificationController._() {
    _authSubscription =
        Supabase.instance.client.auth.onAuthStateChange.listen((data) {
      if (data.event == AuthChangeEvent.signedOut) clear();
    });
  }

  static final NotificationController instance = NotificationController._();

  final NotificationService _service = NotificationService.instance;
  // ignore: unused_field
  late final StreamSubscription<AuthState> _authSubscription;

  List<AppNotification> _items = [];
  bool _isLoading = false;
  bool _hasLoaded = false;
  String? _error;

  List<AppNotification> get notifications => List.unmodifiable(_items);
  int get unreadCount => _items.where((n) => !n.isRead).length;
  bool get isLoading => _isLoading;
  bool get hasLoaded => _hasLoaded;
  String? get error => _error;

  Future<void> load() async {
    if (_isLoading) return;
    _isLoading = true;
    _error = null;
    notifyListeners();

    try {
      _items = await _service.fetchMyNotifications();
      _hasLoaded = true;
    } on NotificationServiceException catch (e) {
      _error = e.message;
    } catch (_) {
      _error = 'Unable to load notifications.';
    } finally {
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Loads once (used by the bell icon).
  Future<void> ensureLoaded() async {
    if (!_hasLoaded) await load();
  }

  Future<void> markAsRead(String id) async {
    final index = _items.indexWhere((n) => n.id == id);
    if (index == -1 || _items[index].isRead) return;

    // Optimistic update: show it as read right away.
    _items[index] = _items[index].copyWith(isRead: true);
    notifyListeners();
    try {
      await _service.markAsRead(id);
    } catch (_) {
      await load();
    }
  }

  Future<void> markAllAsRead() async {
    if (unreadCount == 0) return;
    _items = _items.map((n) => n.copyWith(isRead: true)).toList();
    notifyListeners();
    try {
      await _service.markAllAsRead();
    } catch (_) {
      await load();
    }
  }

  Future<void> remove(String id) async {
    _items.removeWhere((n) => n.id == id);
    notifyListeners();
    try {
      await _service.delete(id);
    } catch (_) {
      await load();
    }
  }

  Future<void> clearAll() async {
    _items = [];
    notifyListeners();
    try {
      await _service.clearAll();
    } catch (_) {
      await load();
    }
  }

  void clear() {
    _items = [];
    _hasLoaded = false;
    _error = null;
    notifyListeners();
  }
}
