import 'dart:async';
import 'dart:io';
import 'package:flutter/foundation.dart';
import '../core/network/api_exception.dart';
import '../data/models/user.dart';
import '../data/repositories/auth_repository.dart';
import '../data/sync/sync_service.dart';

enum AuthStatus { unknown, unauthenticated, authenticated }

class AuthProvider extends ChangeNotifier {
  AuthProvider({required this.repository, required this.sync});

  final AuthRepository repository;
  final SyncService sync;

  AuthStatus _status = AuthStatus.unknown;
  AppUser? _user;
  bool _busy = false;
  String? _error;
  Map<String, String> _fieldErrors = const {};
  String? _notice;

  AuthStatus get status => _status;
  AppUser? get user => _user;
  bool get isAuthenticated => _status == AuthStatus.authenticated;
  bool get busy => _busy;
  String? get error => _error;
  Map<String, String> get fieldErrors => _fieldErrors;

  String? takeNotice() {
    final n = _notice;
    _notice = null;
    return n;
  }

  Future<void> init() async {
    final restored = await repository.restoreSession();
    if (restored != null) {
      _user = restored;
      _status = AuthStatus.authenticated;
      notifyListeners();
      await sync.enable();
      unawaited(_refreshProfileQuietly());
    } else {
      _status = AuthStatus.unauthenticated;
      notifyListeners();
    }
  }

  Future<void> _refreshProfileQuietly() async {
    try {
      _user = await repository.refreshProfile();
      notifyListeners();
    } catch (_) {
      // Ignore any errors
    }
  }

  Future<bool> login(String email, String password) => _authenticate(() => repository.login(email, password));

  Future<bool> register(
    String fullName,
    String email,
    String password, {
    File? avatar,
  }) async {
    _busy = true;
    _error = null;
    _fieldErrors = const {};
    notifyListeners();
    try {
      await repository.register(fullName, email, password, avatar: avatar);
      return true;
    } on ApiException catch (e) {
      _error = e.isNetworkError
          ? 'Cannot reach the server. Check your connection and server address in Settings.'
          : e.message;
      _fieldErrors = e.fieldErrors;
      return false;
    } catch (_) {
      _error = 'Something went wrong. Please try again.';
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<bool> _authenticate(Future<AppUser> Function() action) async {
    _busy = true;
    _error = null;
    _fieldErrors = const {};
    notifyListeners();
    try {
      _user = await action();
      _status = AuthStatus.authenticated;
      await sync.enable();
      return true;
    } on ApiException catch (e) {
      _error = e.isNetworkError ? 'Cannot reach the server. Check your connection and server address in Settings.' : e.message;
      _fieldErrors = e.fieldErrors;
      return false;
    } catch (e) {
      _error = 'Something went wrong. Please try again.';
      return false;
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<String?> updateProfile(Map<String, dynamic> fields) async {
    try {
      _user = await repository.updateProfile(fields);
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.isNetworkError ? 'Profile changes need an internet connection.' : e.displayMessage;
    }
  }

  Future<String?> uploadAvatar(File file) => _updateAvatar(
        () => repository.uploadAvatar(file),
      );

  Future<String?> deleteAvatar() => _updateAvatar(repository.deleteAvatar);

  Future<String?> _updateAvatar(Future<AppUser> Function() update) async {
    try {
      _user = await update();
      notifyListeners();
      return null;
    } on ApiException catch (e) {
      return e.isNetworkError ? 'Profile photos need an internet connection.' : e.displayMessage;
    }
  }

  Future<String?> changePassword(String current, String next) async {
    try {
      await repository.changePassword(current, next);
      return null;
    } on ApiException catch (e) {
      return e.isNetworkError ? 'Changing your password needs an internet connection.' : e.displayMessage;
    }
  }

  Future<String?> deleteAccount() async {
    _busy = true;
    notifyListeners();
    try {
      await sync.disable();
      await repository.deleteAccount();
      _user = null;
      _status = AuthStatus.unauthenticated;
      return null;
    } on ApiException catch (e) {
      await sync.enable();
      return e.isNetworkError
          ? 'Deleting your account needs an internet connection.'
          : e.displayMessage;
    } catch (_) {
      await sync.enable();
      return 'Could not delete your account. Please try again.';
    } finally {
      _busy = false;
      notifyListeners();
    }
  }

  Future<void> logout({String? notice}) async {
    await sync.disable();
    await repository.logout();
    _user = null;
    _status = AuthStatus.unauthenticated;
    _notice = notice;
    notifyListeners();
  }

  void handleUnauthorized() {
    if (_status != AuthStatus.authenticated) return;
    unawaited(logout(notice: 'Your session has expired. Please log in again.'));
  }

  void clearError() {
    _error = null;
    _fieldErrors = const {};
    notifyListeners();
  }
}
