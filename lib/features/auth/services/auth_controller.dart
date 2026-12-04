import 'package:flutter/foundation.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/member_model.dart';
import 'package:google_sign_in/google_sign_in.dart';
/// Authentication + current member, backed by Supabase.
class AuthController extends ChangeNotifier {
  AuthController._();

  static final AuthController instance = AuthController._();

  SupabaseClient get _client => Supabase.instance.client;

  Member? _currentMember;
  bool _isLoading = false;
  static const String _avatarBucket = 'profile-images';
  static const int _maxAvatarBytes = 5 * 1024 * 1024; // 5 MB (bucket limit)

  /// Temporary signed URL of the member's photo (the bucket is private).
  String? _avatarUrl;
  String? get avatarUrl => _avatarUrl;

  Member? get currentMember => _currentMember;
  bool get isLoggedIn => _currentMember != null;
  bool get isAdmin => _currentMember?.isAdmin ?? false;
  bool get isLoading => _isLoading;

  // ---------------------------------------------------------------------------
  // App start: Supabase keeps the session saved on the device.
  // ---------------------------------------------------------------------------

  Future<void> restoreSession() async {
    if (_client.auth.currentUser == null) return;
    try {
      await _loadMember();
    } catch (_) {
      await _client.auth.signOut();
      _currentMember = null;
    }
    notifyListeners();
  } // ← end of restoreSession

  /// Reloads the profile from the database (pull-to-refresh).
  Future<void> refreshMember() async {
    try {
      await _loadMember();
    } catch (_) {
      // Keep the current data if offline
    }
    notifyListeners();
  } // ← end of refreshMember

  // ---------------------------------------------------------------------------
  // Login
  // ---------------------------------------------------------------------------

  /// Returns null on success, or an error message.
  Future<String?> login({
    required String email,
    required String password,
  }) async {
    _setLoading(true);
    try {
      await _client.auth.signInWithPassword(
        email: email.trim().toLowerCase(),
        password: password,
      );
      return await _loadMember();
    } on AuthException catch (e) {
      return _authErrorMessage(e);
    } catch (_) {
      return 'Could not connect. Check your internet and try again.';
    } finally {
      _setLoading(false);
    }
  }


// ---------------------------------------------------------------------------
// Google Login
// ---------------------------------------------------------------------------

  Future<String?> loginWithGoogle() async {
    _setLoading(true);

    try {
      // 1. Open Google account picker
      final googleUser =
      await GoogleSignIn.instance.authenticate();

      // 2. Request authorization for the email scope
      final scopes = ['email'];

      final authorization =
          await googleUser.authorizationClient
              .authorizationForScopes(scopes) ??
              await googleUser.authorizationClient
                  .authorizeScopes(scopes);

      // 3. Get Google ID Token
      final idToken = googleUser.authentication.idToken;

      if (idToken == null) {
        return 'Google did not return an ID Token.';
      }

      // 4. Sign in with Supabase
      await _client.auth.signInWithIdToken(
        provider: OAuthProvider.google,
        idToken: idToken,
        accessToken: authorization.accessToken,
      );

      // 5. Load member profile
      return await _loadMember();

    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) {
        return 'Google sign-in was cancelled.';
      }

      return 'Google sign-in failed: ${e.description ?? e.toString()}';

    } on AuthException catch (e) {
      return _authErrorMessage(e);

    } catch (e) {
      return 'Google sign-in failed. Please try again.';
    } finally {
      _setLoading(false);
    }
  }


  // ---------------------------------------------------------------------------
  // Register
  // ---------------------------------------------------------------------------

  /// Returns null on success, or an error message.
  /// The database trigger creates the `profiles` row automatically
  /// from full_name + phone sent in `data`.
  Future<String?> register({
    required String fullName,
    required String email,
    required String phone,
    required String password,
  }) async {
    _setLoading(true);
    try {
      final response = await _client.auth.signUp(
        email: email.trim().toLowerCase(),
        password: password,
        data: {
          'full_name': fullName.trim(),
          'phone': _normalizePhone(phone),
        },
      );
      // Supabase hides "email already exists" for privacy:
      // it returns a fake user with an empty identities list.
      final identities = response.user?.identities;
      if (identities != null && identities.isEmpty) {
        return 'An account with this email already exists.';
      }
      // "Confirm email" is ON in Supabase -> no session yet
      if (response.session == null) {
        return 'Account created! Check your email to confirm it, then log in.';
      }

      return await _loadMember();
    } on AuthException catch (e) {
      return _authErrorMessage(e);
    } catch (_) {
      return 'Could not connect. Check your internet and try again.';
    } finally {
      _setLoading(false);
    }
  }

  // ---------------------------------------------------------------------------
  // Update profile (name + phone; email goes through Supabase Auth)
  // ---------------------------------------------------------------------------

  /// Returns null on success, or an error message.
  Future<String?> updateProfile({
    required String fullName,
    required String email,
    required String phone,
  }) async {
    final current = _currentMember;
    if (current == null) return 'You are not logged in.';

    _setLoading(true);
    try {
      await _client.from('profiles').update({
        'full_name': fullName.trim(),
        'phone': _normalizePhone(phone),
      }).eq('id', current.id);

      final newEmail = email.trim().toLowerCase();
      if (newEmail != current.email) {
        // Supabase sends a confirmation link before the email changes
        await _client.auth.updateUser(UserAttributes(email: newEmail));
      }

      return await _loadMember();
    } on PostgrestException catch (e) {
      if (e.code == '23505') {
        return 'This phone number is already used by another account.';
      }
      return e.message;
    } on AuthException catch (e) {
      return _authErrorMessage(e);
    } catch (_) {
      return 'Could not connect. Check your internet and try again.';
    } finally {
      _setLoading(false);
    }
  }
  // ---------------------------------------------------------------------------
  // Profile photo (Supabase Storage: profile-images/{userId}/avatar.ext)
  // ---------------------------------------------------------------------------

  /// Uploads (or replaces) the member's photo. Returns null on success.
  Future<String?> uploadProfileImage({
    required Uint8List bytes,
    required String fileName,
  }) async {
    final current = _currentMember;
    if (current == null) return 'You are not logged in.';

    final ext = fileName.split('.').last.toLowerCase();
    final contentType = switch (ext) {
      'jpg' || 'jpeg' => 'image/jpeg',
      'png' => 'image/png',
      'webp' => 'image/webp',
      _ => null,
    };
    if (contentType == null) {
      return 'Please choose a JPG, PNG or WebP image.';
    }
    if (bytes.length > _maxAvatarBytes) {
      return 'This image is too large. The maximum size is 5 MB.';
    }

    _setLoading(true);
    try {
      // Storage policy: the first folder MUST be the user's id
      final path = '${current.id}/avatar.${ext == 'jpeg' ? 'jpg' : ext}';

      await _client.storage.from(_avatarBucket).uploadBinary(
        path,
        bytes,
        fileOptions: FileOptions(contentType: contentType, upsert: true),
      );

      await _client
          .from('profiles')
          .update({'image_path': path}).eq('id', current.id);

      // Delete the old file if the extension changed (e.g. .png -> .jpg)
      final oldPath = current.imagePath;
      if (oldPath != null && oldPath != path) {
        try {
          await _client.storage.from(_avatarBucket).remove([oldPath]);
        } catch (_) {
          // Not critical
        }
      }

      return await _loadMember();
    } on StorageException catch (e) {
      return 'Upload failed: ${e.message}';
    } on PostgrestException catch (e) {
      return e.message;
    } catch (_) {
      return 'Could not connect. Check your internet and try again.';
    } finally {
      _setLoading(false);
    }
  }

  /// Deletes the member's photo. Returns null on success.
  Future<String?> removeProfileImage() async {
    final current = _currentMember;
    final path = current?.imagePath;
    if (current == null || path == null) return null;

    _setLoading(true);
    try {
      await _client.storage.from(_avatarBucket).remove([path]);
      await _client
          .from('profiles')
          .update({'image_path': null}).eq('id', current.id);
      return await _loadMember();
    } on StorageException catch (e) {
      return 'Could not remove the photo: ${e.message}';
    } on PostgrestException catch (e) {
      return e.message;
    } catch (_) {
      return 'Could not connect. Check your internet and try again.';
    } finally {
      _setLoading(false);
    }
  }

  /// Private bucket -> a link that works for 1 hour.
  Future<String?> _createAvatarUrl(String? path) async {
    if (path == null || path.isEmpty) return null;
    try {
      return await _client.storage
          .from(_avatarBucket)
          .createSignedUrl(path, 60 * 60);
    } catch (_) {
      return null; // fall back to initials
    }
  }
  // ---------------------------------------------------------------------------
  // Logout + password reset
  // ---------------------------------------------------------------------------

  Future<void> logout() async {
    try {
      await _client.auth.signOut();
    } finally {
      _currentMember = null;
      _avatarUrl = null;
      notifyListeners();
    }
  }

  /// Always "succeeds" so the app never reveals which emails are registered.
  /// Returns null on success, or an error message.
  /// Unknown emails still "succeed" so the app never reveals
  /// which emails are registered.

  Future<String?> requestPasswordReset(String email) async {
    try {
      await _client.auth.resetPasswordForEmail(
        email.trim().toLowerCase(),
      );

      return null;
    } on AuthException catch (e) {
      if (e.statusCode == '429') {
        return 'Too many emails were sent. Please try again later.';
      }

      return 'Could not send the reset code. Please try again.';
    } catch (_) {
      return 'Could not connect. Check your internet and try again.';
    }
  }

  /// Step 2 of password reset: verify the code from the email,
  /// then save the new password. Returns null on success.
  Future<String?> resetPasswordWithCode({
    required String email,
    required String code,
    required String newPassword,
  }) async {
    try {
      // A valid recovery code gives a temporary session
      await _client.auth.verifyOTP(
        email: email.trim().toLowerCase(),
        token: code.trim(),
        type: OtpType.recovery,
      );
      await _client.auth.updateUser(UserAttributes(password: newPassword));
      return null;
    } on AuthException catch (e) {
      final message = e.message.toLowerCase();
      if (e.code == 'otp_expired' ||
          message.contains('expired') ||
          message.contains('invalid')) {
        return 'The code is invalid or has expired. Request a new one.';
      }
      if (e.code == 'same_password') {
        return 'Choose a password different from your old one.';
      }
      if (e.code == 'weak_password') {
        return 'Password is too weak. Use letters and numbers.';
      }
      return e.message;
    } catch (_) {
      return 'Could not connect. Check your internet and try again.';
    } finally {
      // End the temporary session: the user logs in with the new password
      if (_currentMember == null && _client.auth.currentSession != null) {
        await _client.auth.signOut();
      }
    }
  }

  // ---------------------------------------------------------------------------
  // Helpers
  // ---------------------------------------------------------------------------

  /// Loads the logged-in user's row from `profiles`.
  /// Returns an error message if the account is not active.
  Future<String?> _loadMember() async {
    final user = _client.auth.currentUser;
    if (user == null) {
      _currentMember = null;
      return 'Session expired. Please log in again.';
    }

    final profile = await _client
        .from('profiles')
        .select()
        .eq('id', user.id)
        .single();

    final member = Member.fromProfile(profile, email: user.email ?? '');

    if (!member.isAccountActive) {
      await _client.auth.signOut();
      _currentMember = null;
      return 'Your account is ${member.accountStatus}. '
          'Please contact the club.';
    }

    _currentMember = member;
    _avatarUrl = await _createAvatarUrl(member.imagePath);
    return null;
  }

  /// "+20 100-123 4567" -> "+201001234567"
  /// "+20 101 234 5678" / "00201012345678" -> "01012345678"
  String _normalizePhone(String phone) {
    var p = phone.replaceAll(RegExp(r'[\s\-()]'), '');
    if (p.startsWith('+20')) p = '0${p.substring(3)}';
    if (p.startsWith('0020')) p = '0${p.substring(4)}';
    return p;
  }

  String _authErrorMessage(AuthException e) {
    final message = e.message.toLowerCase();

    if (e.code == 'invalid_credentials' ||
        message.contains('invalid login')) {
      return 'Incorrect email or password.';
    }
    if (e.code == 'email_not_confirmed' || message.contains('not confirmed')) {
      return 'Please confirm your email first, then log in.';
    }
    if (e.code == 'user_already_exists' ||
        message.contains('already registered')) {
      return 'An account with this email already exists.';
    }
    // The trigger failed -> phone is UNIQUE in `profiles`
    if (message.contains('database error saving new user')) {
      return 'This phone number is already registered.';
    }
    if (e.code == 'weak_password') {
      return 'Password is too weak. Use letters and numbers.';
    }
    if (e.statusCode == '429') {
      return 'Too many attempts. Please wait a moment and try again.';
    }
    return e.message;
  }

  void _setLoading(bool value) {
    _isLoading = value;
    notifyListeners();
  }
}