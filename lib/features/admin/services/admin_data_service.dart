import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/admin_dashboard_model.dart';
import 'admin_service_base.dart';

/// Reads and writes all admin data in Supabase.
///
/// Every list is returned as `Map<String, dynamic>` with the keys the admin
/// screens use. Only existing tables, grants and RLS policies are used, plus
/// one small RPC (`admin_set_member_status`, see
/// supabase/migrations/admin_member_status.sql).
class AdminDataService {
  AdminDataService._();

  static SupabaseClient get _db => AdminServiceBase.client;

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  static const _weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  static const facilityBucket = 'facility-images';
  static const eventBucket = 'event-images';

  // ───────────────────────── helpers ─────────────────────────
  static String _cap(String s) =>
      s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

  static String _short(String prefix, String uuid) {
    final clean = uuid.replaceAll('-', '');
    final head = clean.length >= 6 ? clean.substring(0, 6) : clean;
    return '$prefix-${head.toUpperCase()}';
  }

  /// Member ID shown everywhere: `membership_number`, or a short ID built
  /// from the user's UUID when no membership number was assigned yet.
  static String _memberId(dynamic profile, dynamic uuid) {
    final n = profile is Map ? profile['membership_number'] : null;
    if (n is String && n.trim().isNotEmpty) return n.trim();
    return _short('M', '$uuid');
  }

  static String _who(dynamic profile) =>
      profile is Map ? '${profile['full_name'] ?? 'Member'}' : 'Member';

  static String _phoneOf(dynamic profile) {
    final p = profile is Map ? profile['phone'] : null;
    return (p is String && p.trim().isNotEmpty) ? p.trim() : '—';
  }

  static String _two(int n) => n.toString().padLeft(2, '0');

  /// "2026-12-03 18:30" in local time.
  static String _dayTime(dynamic iso) {
    final d = DateTime.tryParse('$iso')?.toLocal();
    if (d == null) return '—';
    return '${AdminServiceBase.sqlDate(d)} ${_two(d.hour)}:${_two(d.minute)}';
  }

  static int _daysUntil(String endDate) {
    final end = DateTime.tryParse(endDate);
    if (end == null) return 0;
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    return DateTime(end.year, end.month, end.day).difference(today).inDays;
  }

  static String _hm(dynamic t) {
    final s = '$t';
    return s.length >= 5 ? s.substring(0, 5) : s;
  }

  static String _day(dynamic iso) {
    final d = DateTime.tryParse('$iso')?.toLocal();
    return d == null ? '—' : AdminServiceBase.sqlDate(d);
  }

  static String _time(String input, String label) {
    final m = RegExp(r'^([01]?\d|2[0-3]):([0-5]\d)$').firstMatch(input.trim());
    if (m == null) {
      throw AdminServiceException('$label must look like 09:00 (HH:MM).');
    }
    return '${m.group(1)!.padLeft(2, '0')}:${m.group(2)}:00';
  }

  static num _number(String input, String label, {bool integer = false}) {
    final v = integer ? int.tryParse(input.trim()) : num.tryParse(input.trim());
    if (v == null || v < 0) {
      throw AdminServiceException('$label must be a valid number.');
    }
    return v;
  }

  static String _required(String? v, String label) {
    final s = (v ?? '').trim();
    if (s.isEmpty) throw AdminServiceException('$label is required.');
    return s;
  }

  /// RLS silently filters rows the admin may not change. Treat "0 rows
  /// changed" as a permission problem instead of a fake success.
  static void _ensureChanged(List<dynamic> rows) {
    if (rows.isEmpty) {
      throw AdminServiceException(
        'Nothing was changed. The database did not allow this action for '
            'your admin account.',
        code: '42501',
      );
    }
  }

  /// Public URL of a file in a public bucket (facility / event images).
  static String? imageUrl(String bucket, dynamic path) {
    final p = '${path ?? ''}'.trim();
    if (p.isEmpty) return null;
    if (p.startsWith('http://') || p.startsWith('https://')) return p;
    try {
      return _db.storage.from(bucket).getPublicUrl(p);
    } catch (_) {
      return null;
    }
  }

  // ───────────────────────── members ─────────────────────────
  static Future<List<Map<String, dynamic>>> members() {
    return AdminServiceBase.guard(() async {
      final rows = await AdminServiceBase.fetchAllPages(
            () => _db
            .from('profiles')
            .select('id, full_name, phone, membership_number, account_status, '
            'created_at, subscriptions(start_date, end_date, '
            'membership_plans(plan_name))')
            .eq('role', 'member')
            .order('created_at', ascending: false),
      );
      final today = AdminServiceBase.sqlDate(DateTime.now());
      return rows.map((r) {
        String? plan; // plan with the latest end date
        String? end;
        String? start;
        String? currentPlan; // plan that covers today
        String? currentEnd;
        for (final sub in (r['subscriptions'] as List? ?? const [])) {
          final e = '${sub['end_date']}';
          final st = '${sub['start_date']}';
          final p = sub['membership_plans'];
          final name = p is Map ? p['plan_name'] as String? : null;
          if (end == null || e.compareTo(end) > 0) {
            end = e;
            start = st;
            plan = name;
          }
          if (st.compareTo(today) <= 0 &&
              e.compareTo(today) >= 0 &&
              (currentEnd == null || e.compareTo(currentEnd) > 0)) {
            currentEnd = e;
            currentPlan = name;
          }
        }
        final account = '${r['account_status']}';
        final valid = end != null && end.compareTo(today) >= 0;
        final status = account == 'suspended'
            ? 'Suspended'
            : account == 'inactive'
            ? 'Inactive'
            : (valid ? 'Active' : 'Expired');
        return {
          'uuid': r['id'],
          'id': _memberId(r, r['id']),
          'name': (r['full_name'] as String?) ?? 'Member',
          'phone': (r['phone'] as String?) ?? '—',
          'plan': plan ?? 'No plan',
          'currentPlan': currentPlan,
          'status': status,
          'account': _cap(account),
          'start': start ?? '—',
          'expiry': end ?? '—',
          'daysLeft': valid ? _daysUntil(end) : null,
          'joined': _day(r['created_at']),
          'createdAt': r['created_at'],
        };
      }).toList();
    });
  }

  /// Suspends / re-activates a member. `status` = 'active' | 'suspended'.
  /// Goes through the `admin_set_member_status` RPC because admins are not
  /// allowed to update `profiles.account_status` directly (by design).
  static Future<void> setMemberStatus(String uuid, String status) =>
      AdminServiceBase.guard(() async {
        try {
          await _db.rpc('admin_set_member_status', params: {
            'p_user_id': uuid,
            'p_status': status,
          });
        } on PostgrestException catch (e) {
          if (e.code == 'PGRST202') {
            throw AdminServiceException(
              'The database function admin_set_member_status is missing. '
                  'Run supabase/migrations/admin_member_status.sql in the '
                  'Supabase SQL editor.',
              code: e.code,
            );
          }
          rethrow;
        }
      });

  // ───────────────────── subscriptions & plans ─────────────────────
  static Future<List<Map<String, dynamic>>> subscriptions() {
    return AdminServiceBase.guard(() async {
      final rows = await AdminServiceBase.fetchAllPages(
            () => _db
            .from('subscriptions')
            .select('id, user_id, start_date, end_date, created_at, '
            'profiles(full_name, phone, membership_number), '
            'membership_plans(plan_name, price, duration_days)')
            .order('end_date', ascending: false),
      );
      final today = AdminServiceBase.sqlDate(DateTime.now());
      return rows.map((r) {
        final p = r['profiles'];
        final pl = r['membership_plans'];
        final end = '${r['end_date']}';
        final active = end.compareTo(today) >= 0;
        return {
          'uuid': r['id'],
          'memberId': _memberId(p, r['user_id']),
          'name': _who(p),
          'phone': _phoneOf(p),
          'plan': pl is Map ? (pl['plan_name'] ?? '—') : '—',
          'price': pl is Map ? pl['price'] : null,
          'durationDays': pl is Map ? pl['duration_days'] : null,
          'start': '${r['start_date']}',
          'expiry': end,
          'daysLeft': active ? _daysUntil(end) : null,
          'created': _dayTime(r['created_at']),
          'status': active ? 'Active' : 'Expired',
        };
      }).toList();
    });
  }

  static Future<List<Map<String, dynamic>>> plans() {
    return AdminServiceBase.guard(() async {
      final rows = await _db
          .from('membership_plans')
          .select()
          .order('price', ascending: true);
      return rows.map((r) {
        final days = (r['duration_days'] as num).toInt();
        final guests = (r['max_guests_per_month'] as num).toInt();
        return {
          'id': r['id'],
          'name': r['plan_name'],
          'price': r['price'],
          'durationDays': days,
          'maxGuests': guests,
          'duration': '$days days',
          'perks':
          guests == 0 ? 'No guest passes' : 'Up to $guests guests / month',
          'active': r['is_active'] == true,
        };
      }).toList();
    });
  }

  static Map<String, dynamic> _planData(Map<String, String> f) {
    final days =
    _number(f['days'] ?? '', 'Duration (days)', integer: true);
    if (days <= 0) {
      throw AdminServiceException('Duration must be at least 1 day.');
    }
    return {
      'plan_name': _required(f['name'], 'Plan name'),
      'price': _number(f['price'] ?? '', 'Price'),
      'duration_days': days,
      'max_guests_per_month':
      _number(f['guests'] ?? '', 'Guests per month', integer: true),
    };
  }

  static Future<void> createPlan(Map<String, String> f) =>
      AdminServiceBase.guard(() async {
        await _db.from('membership_plans').insert(_planData(f));
      });

  static Future<void> updatePlan(dynamic id, Map<String, String> f) =>
      AdminServiceBase.guard(() async {
        final res = await _db
            .from('membership_plans')
            .update(_planData(f))
            .eq('id', id)
            .select('id');
        _ensureChanged(res);
      });

  static Future<void> setPlanActive(dynamic id, bool active) =>
      AdminServiceBase.guard(() async {
        final res = await _db
            .from('membership_plans')
            .update({'is_active': active})
            .eq('id', id)
            .select('id');
        _ensureChanged(res);
      });

  // ───────────────────────── facilities ─────────────────────────
  static Future<List<Map<String, dynamic>>> facilities() {
    return AdminServiceBase.guard(() async {
      final rows = await _db.from('facilities').select().order('name');
      return rows.map((r) {
        return {
          'id': r['id'],
          'name': r['name'],
          'description': r['description'] ?? '',
          'price': r['price'],
          'opening': _hm(r['opening_time']),
          'closing': _hm(r['closing_time']),
          'slot': (r['slot_duration_minutes'] as num).toInt(),
          'imagePath': r['image_path'],
          'imageUrl': imageUrl(facilityBucket, r['image_path']),
          'available': r['is_active'] == true,
        };
      }).toList();
    });
  }

  static Map<String, dynamic> _facilityData(Map<String, String> f) {
    final opening = _time(f['opening'] ?? '', 'Opening time');
    final closing = _time(f['closing'] ?? '', 'Closing time');
    if (closing.compareTo(opening) <= 0) {
      throw AdminServiceException('Closing time must be after opening time.');
    }
    final slot =
    _number(f['slot'] ?? '', 'Slot duration (minutes)', integer: true);
    if (slot <= 0) {
      throw AdminServiceException('Slot duration must be more than 0.');
    }
    return {
      'name': _required(f['name'], 'Facility name'),
      'description': (f['description'] ?? '').trim(),
      'price': _number(f['price'] ?? '', 'Price'),
      'opening_time': opening,
      'closing_time': closing,
      'slot_duration_minutes': slot,
    };
  }

  static Future<void> createFacility(
      Map<String, String> f, {
        required String? imagePath,
      }) =>
      AdminServiceBase.guard(() async {
        if (imagePath == null || imagePath.isEmpty) {
          throw AdminServiceException('Please choose an image.');
        }
        await _db
            .from('facilities')
            .insert({..._facilityData(f), 'image_path': imagePath});
      });

  static Future<void> updateFacility(
      dynamic id,
      Map<String, String> f, {
        String? imagePath,
      }) =>
      AdminServiceBase.guard(() async {
        final res = await _db
            .from('facilities')
            .update({
          ..._facilityData(f),
          ?imagePath != null ? 'image_path' : null: imagePath,
        })
            .eq('id', id)
            .select('id');
        _ensureChanged(res);
      });

  static Future<void> setFacilityActive(dynamic id, bool active) =>
      AdminServiceBase.guard(() async {
        final res = await _db
            .from('facilities')
            .update({'is_active': active})
            .eq('id', id)
            .select('id');
        _ensureChanged(res);
      });

  static Future<void> deleteFacility(dynamic id) =>
      AdminServiceBase.guard(() async {
        final res =
        await _db.from('facilities').delete().eq('id', id).select('id');
        _ensureChanged(res);
      });

  // ───────────────────────── events ─────────────────────────
  static Future<List<Map<String, dynamic>>> events() {
    return AdminServiceBase.guard(() async {
      final rows = await _db
          .from('events')
          .select('id, title, description, image_path, event_date, start_time, '
          'end_time, capacity, status, facility_id, facilities(name), '
          'event_registrations(status, registration_date, user_id, '
          'profiles(full_name, phone, membership_number))')
          .order('event_date', ascending: false);
      return rows.map((r) {
        final registrants = <Map<String, String>>[];
        for (final x in (r['event_registrations'] as List? ?? const [])) {
          if (x['status'] == 'cancelled') continue;
          final p = x['profiles'];
          registrants.add({
            'name': _who(p),
            'memberId': _memberId(p, x['user_id']),
            'phone': _phoneOf(p),
            'status': _cap('${x['status']}'),
            'since': _day(x['registration_date']),
          });
        }
        final fac = r['facilities'];
        return {
          'id': r['id'],
          'title': r['title'],
          'description': r['description'] ?? '',
          'location': fac is Map ? (fac['name'] ?? '') : '',
          'date': '${r['event_date']}',
          'start': _hm(r['start_time']),
          'end': _hm(r['end_time']),
          'capacity': (r['capacity'] as num).toInt(),
          'registered': registrants.length,
          'registrants': registrants,
          'statusRaw': '${r['status']}',
          'status': _cap('${r['status']}'),
          'imagePath': r['image_path'],
          'imageUrl': imageUrl(eventBucket, r['image_path']),
        };
      }).toList();
    });
  }

  static Future<Map<String, dynamic>> _eventData(Map<String, String> f) async {
    final name = _required(f['location'], 'Location (facility)');
    final fac = await _db
        .from('facilities')
        .select('id')
        .eq('name', name)
        .limit(1);
    if (fac.isEmpty) {
      throw AdminServiceException('No facility named "$name".');
    }
    final date = _required(f['date'], 'Date');
    if (DateTime.tryParse(date) == null) {
      throw AdminServiceException('Date is not valid.');
    }
    final start = _time(f['start'] ?? '', 'Start time');
    final end = _time(f['end'] ?? '', 'End time');
    if (end.compareTo(start) <= 0) {
      throw AdminServiceException('End time must be after start time.');
    }
    final capacity = _number(f['capacity'] ?? '', 'Capacity', integer: true);
    if (capacity <= 0) {
      throw AdminServiceException('Capacity must be more than 0.');
    }
    return {
      'title': _required(f['title'], 'Event title'),
      'description': (f['description'] ?? '').trim(),
      'event_date': date,
      'start_time': start,
      'end_time': end,
      'capacity': capacity,
      'facility_id': fac.first['id'],
    };
  }

  static Future<void> createEvent(
      Map<String, String> f, {
        required String? imagePath,
        String status = 'published',
      }) =>
      AdminServiceBase.guard(() async {
        if (imagePath == null || imagePath.isEmpty) {
          throw AdminServiceException('Please choose an image.');
        }
        final data = await _eventData(f);
        await _db
            .from('events')
            .insert({...data, 'image_path': imagePath, 'status': status});
      });

  static Future<void> updateEvent(
      dynamic id,
      Map<String, String> f, {
        String? imagePath,
      }) =>
      AdminServiceBase.guard(() async {
        final data = await _eventData(f);
        final res = await _db
            .from('events')
            .update({...data, ?imagePath != null ? 'image_path' : null: imagePath})
            .eq('id', id)
            .select('id');
        _ensureChanged(res);
      });

  /// status: draft | published | cancelled | completed
  static Future<void> setEventStatus(dynamic id, String status) =>
      AdminServiceBase.guard(() async {
        final res = await _db
            .from('events')
            .update({'status': status})
            .eq('id', id)
            .select('id');
        _ensureChanged(res);
      });

  static Future<void> deleteEvent(dynamic id) =>
      AdminServiceBase.guard(() async {
        final res = await _db.from('events').delete().eq('id', id).select('id');
        _ensureChanged(res);
      });

  // ───────────────────────── images ─────────────────────────
  /// Detects the real image type from the file bytes, so the Content-Type
  /// always matches what the bucket allows (jpeg / png / webp).
  static ({String ext, String mime}) _sniffImage(Uint8List b) {
    if (b.length >= 12 &&
        b[0] == 0x52 && b[1] == 0x49 && b[2] == 0x46 && b[3] == 0x46 &&
        b[8] == 0x57 && b[9] == 0x45 && b[10] == 0x42 && b[11] == 0x50) {
      return (ext: 'webp', mime: 'image/webp');
    }
    if (b.length >= 8 &&
        b[0] == 0x89 && b[1] == 0x50 && b[2] == 0x4E && b[3] == 0x47) {
      return (ext: 'png', mime: 'image/png');
    }
    if (b.length >= 3 && b[0] == 0xFF && b[1] == 0xD8 && b[2] == 0xFF) {
      return (ext: 'jpg', mime: 'image/jpeg');
    }
    throw AdminServiceException('Please choose a JPG, PNG or WEBP image.');
  }

  /// Uploads to a public bucket ('facility-images' or 'event-images') and
  /// returns the path to store in `image_path`.
  static Future<String> uploadImage({
    required String bucket,
    required Uint8List bytes,
    required String fileName,
  }) =>
      AdminServiceBase.guard(() async {
        final type = _sniffImage(bytes);
        final path = '${DateTime.now().millisecondsSinceEpoch}.${type.ext}';
        await _db.storage.from(bucket).uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: type.mime),
        );
        return path;
      });

  // ───────────────────────── bookings ─────────────────────────
  static Future<List<Map<String, dynamic>>> bookings() {
    return AdminServiceBase.guard(() async {
      final rows = await AdminServiceBase.fetchAllPages(
            () => _db
            .from('bookings')
            .select('id, user_id, booking_date, start_time, end_time, status, '
            'price, created_at, '
            'profiles(full_name, phone, membership_number), '
            'facilities(name), payments(status, receipt_number, amount)')
            .order('booking_date', ascending: false)
            .order('start_time', ascending: false),
      );
      return rows.map((r) {
        final p = r['profiles'];
        final f = r['facilities'];

        // Prefer the paid payment, otherwise a refunded one.
        Map? pay;
        for (final x in (r['payments'] as List? ?? const [])) {
          if (x['status'] == 'paid') {
            pay = x as Map;
            break;
          }
          if (pay == null && x['status'] == 'refunded') pay = x as Map;
        }

        return {
          'uuid': r['id'],
          'id': _short('B', '${r['id']}'),
          'facility': f is Map ? (f['name'] ?? 'Facility') : 'Facility',
          'member': _who(p),
          'memberId': _memberId(p, r['user_id']),
          'phone': _phoneOf(p),
          'date': '${r['booking_date']}',
          'slot': '${_hm(r['start_time'])} - ${_hm(r['end_time'])}',
          'price': r['price'],
          'created': _dayTime(r['created_at']),
          'payment': pay == null ? 'Not paid' : _cap('${pay['status']}'),
          'receipt': pay == null ? '—' : '${pay['receipt_number'] ?? '—'}',
          'status': _cap('${r['status']}'),
        };
      }).toList();
    });
  }

  /// Cancels a booking. The database trigger marks a paid payment as
  /// `refunded`; the real Stripe refund is then requested from the
  /// `refund-booking-payment` Edge Function.
  ///
  /// Returns a warning text if the booking was cancelled but the refund step
  /// needs attention, otherwise `null`.
  static Future<String?> cancelBooking(String uuid) async {
    await AdminServiceBase.guard(() async {
      final res = await _db
          .from('bookings')
          .update({'status': 'cancelled'})
          .eq('id', uuid)
          .select('id');
      _ensureChanged(res);
    });

    try {
      await _db.functions.invoke(
        'refund-booking-payment',
        body: {'booking_id': uuid},
      );
      return null;
    } on FunctionException catch (e) {
      final d = e.details;
      final msg = d is Map && d['error'] is String
          ? d['error'] as String
          : 'refund service unavailable';
      return 'Booking cancelled, but the Stripe refund failed: $msg. '
          'Check the payment in Stripe.';
    } catch (_) {
      return 'Booking cancelled, but the refund could not be confirmed. '
          'Check the payment in Stripe.';
    }
  }

  static Future<void> completeBooking(String uuid) =>
      AdminServiceBase.guard(() async {
        final res = await _db
            .from('bookings')
            .update({'status': 'completed'})
            .eq('id', uuid)
            .select('id');
        _ensureChanged(res);
      });

  // ───────────────────────── payments ─────────────────────────
  static Future<List<Map<String, dynamic>>> payments() {
    return AdminServiceBase.guard(() async {
      final rows = await AdminServiceBase.fetchAllPages(
            () => _db
            .from('payments')
            .select('id, user_id, purpose, amount, status, created_at, '
            'receipt_number, transaction_reference, '
            'profiles(full_name, phone, membership_number), '
            'bookings(booking_date, start_time, end_time, facilities(name)), '
            'subscriptions(start_date, end_date, membership_plans(plan_name))')
            .order('created_at', ascending: false),
      );
      return rows.map((r) {
        final p = r['profiles'];
        final isSub = r['purpose'] == 'subscription';

        // What was paid for.
        final extra = <String, String>{};
        final b = r['bookings'];
        final sub = r['subscriptions'];
        if (!isSub && b is Map) {
          final f = b['facilities'];
          extra['Facility'] = f is Map ? '${f['name'] ?? '—'}' : '—';
          extra['Booking date'] = '${b['booking_date']}';
          extra['Time slot'] =
          '${_hm(b['start_time'])} - ${_hm(b['end_time'])}';
        }
        if (isSub && sub is Map) {
          final pl = sub['membership_plans'];
          extra['Plan'] = pl is Map ? '${pl['plan_name'] ?? '—'}' : '—';
          extra['Period'] = '${sub['start_date']} → ${sub['end_date']}';
        }

        return {
          'uuid': r['id'],
          'id': (r['receipt_number'] as String?) ?? _short('P', '${r['id']}'),
          'member': _who(p),
          'memberId': _memberId(p, r['user_id']),
          'phone': _phoneOf(p),
          'type': isSub ? 'Membership payment' : 'Booking payment',
          'amount': r['amount'],
          'date': _day(r['created_at']),
          'paidAt': _dayTime(r['created_at']),
          'reference': '${r['transaction_reference'] ?? '—'}',
          'extra': extra,
          'status': _cap('${r['status']}'),
        };
      }).toList();
    });
  }

  // ───────────────────────── guests ─────────────────────────
  static Future<List<Map<String, dynamic>>> guests() {
    return AdminServiceBase.guard(() async {
      final rows = await AdminServiceBase.fetchAllPages(
            () => _db
            .from('guest_invitations')
            .select('id, member_id, guest_name, guest_phone, visit_date, '
            'invitation_code, status, created_at, expires_at, '
            'profiles(full_name, phone, membership_number)')
            .order('visit_date', ascending: false),
      );
      final now = DateTime.now().toUtc();
      return rows.map((r) {
        final p = r['profiles'];
        final expires = DateTime.tryParse('${r['expires_at']}');
        final expired = r['status'] == 'inactive' ||
            (expires != null && expires.isBefore(now));
        return {
          'uuid': r['id'],
          'name': r['guest_name'],
          'phone': r['guest_phone'],
          'invitedBy': _who(p),
          'memberId': _memberId(p, r['member_id']),
          'memberPhone': _phoneOf(p),
          'code': '${r['invitation_code'] ?? '—'}',
          'date': '${r['visit_date']}',
          'created': _dayTime(r['created_at']),
          'expires': _dayTime(r['expires_at']),
          'status': expired ? 'Expired' : 'Active',
        };
      }).toList();
    });
  }

  // ───────────────────────── dashboard ─────────────────────────
  static Future<AdminDashboardData> dashboard() {
    return AdminServiceBase.guard(() async {
      final now = DateTime.now();
      final today = AdminServiceBase.sqlDate(now);

      // The 3 queries run in parallel.
      final (members, bookings, payments) = await (
      AdminDataService.members(),
      AdminServiceBase.fetchAllPages(
            () => _db
            .from('bookings')
            .select('id, user_id, booking_date, status, price, created_at, '
            'profiles(full_name, membership_number), facilities(name)')
            .order('created_at', ascending: false),
      ),
      AdminServiceBase.fetchAllPages(
            () => _db
            .from('payments')
            .select('id, user_id, amount, status, created_at, purpose, '
            'profiles(full_name, membership_number)')
            .order('created_at', ascending: false),
      ),
      ).wait;

      // Revenue: paid payments, last 6 months.
      final monthKeys = <String>[];
      final monthLabels = <String>[];
      for (var i = 5; i >= 0; i--) {
        final d = DateTime(now.year, now.month - i, 1);
        monthKeys.add('${d.year}-${d.month}');
        monthLabels.add(_months[d.month - 1]);
      }
      final revenue = {for (final k in monthKeys) k: 0.0};
      final thisMonthKey = '${now.year}-${now.month}';
      var totalPaid = 0.0;
      var paidThisMonth = 0.0;
      for (final p in payments) {
        if (p['status'] != 'paid') continue;
        final amount = (p['amount'] as num).toDouble();
        totalPaid += amount;
        final d = DateTime.tryParse('${p['created_at']}')?.toLocal();
        if (d == null) continue;
        final key = '${d.year}-${d.month}';
        if (key == thisMonthKey) paidThisMonth += amount;
        if (revenue.containsKey(key)) revenue[key] = revenue[key]! + amount;
      }

      // Bookings per weekday of the current week (Mon..Sun), not cancelled.
      final monday = DateTime(now.year, now.month, now.day)
          .subtract(Duration(days: now.weekday - 1));
      final perDay = List<double>.filled(7, 0);
      var bookingsToday = 0;
      for (final b in bookings) {
        if (b['status'] == 'cancelled') continue;
        final date = '${b['booking_date']}';
        if (date == today) bookingsToday++;
        final d = DateTime.tryParse(date);
        if (d == null) continue;
        final diff = DateTime(d.year, d.month, d.day).difference(monday).inDays;
        if (diff >= 0 && diff < 7) perDay[diff] += 1;
      }

      // Members by plan: every ACTIVE member counted once, by the plan that
      // covers today. Suspended / inactive / expired members are left out,
      // so the chart changes when a member is suspended or re-activated.
      final dist = <String, double>{};
      for (final m in members) {
        if (m['status'] != 'Active') continue;
        final name = '${m['currentPlan'] ?? m['plan']}';
        dist[name] = (dist[name] ?? 0) + 1;
      }

      // New members this month.
      var newMembers = 0;
      for (final m in members) {
        final d = DateTime.tryParse('${m['createdAt']}')?.toLocal();
        if (d != null && d.year == now.year && d.month == now.month) {
          newMembers++;
        }
      }

      // Recent activity: latest paid payments and bookings (with member ID).
      final events = <(DateTime, Map<String, String>)>[];
      for (final p in payments.where((p) => p['status'] == 'paid').take(5)) {
        final d = DateTime.tryParse('${p['created_at']}')?.toLocal();
        if (d == null) continue;
        final prof = p['profiles'];
        events.add((
        d,
        {
          'title': '${p['purpose'] == 'subscription' ? 'Membership' : 'Booking'} '
              'payment — ${_who(prof)}',
          'sub': '\$${_money(p['amount'])} • ${_memberId(prof, p['user_id'])} '
              '• ${_ago(d)}',
          'tag': 'PAID',
        }
        ));
      }
      for (final b in bookings.take(5)) {
        final d = DateTime.tryParse('${b['created_at']}')?.toLocal();
        if (d == null) continue;
        final prof = b['profiles'];
        final fac = b['facilities'] is Map ? b['facilities']['name'] : 'Facility';
        events.add((
        d,
        {
          'title': '$fac booked — ${_who(prof)}',
          'sub': '\$${_money(b['price'])} • ${_memberId(prof, b['user_id'])} '
              '• ${_ago(d)}',
          'tag': 'BOOKING',
        }
        ));
      }
      events.sort((a, b) => b.$1.compareTo(a.$1));

      return AdminDashboardData(
        totalMembers: members.length,
        activeMembers: members.where((m) => m['status'] == 'Active').length,
        expiredMembers: members.where((m) => m['status'] == 'Expired').length,
        newMembersThisMonth: newMembers,
        totalBookings: bookings.length,
        bookingsToday: bookingsToday,
        totalPayments: totalPaid,
        paymentsThisMonth: paidThisMonth,
        revenueLabels: monthLabels,
        revenueValues: [for (final k in monthKeys) revenue[k]!],
        bookingLabels: _weekdays,
        bookingValues: perDay,
        planDistribution: dist,
        activity: events.take(5).map((e) => e.$2).toList(),
      );
    });
  }

  static String _money(dynamic v) {
    final n = (v as num?) ?? 0;
    return n % 1 == 0 ? n.toInt().toString() : n.toStringAsFixed(2);
  }

  static String _ago(DateTime d) {
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    return '${diff.inDays}d ago';
  }
}