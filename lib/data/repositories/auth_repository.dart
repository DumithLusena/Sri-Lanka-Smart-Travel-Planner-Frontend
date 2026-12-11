import 'dart:io';
import '../../core/storage/token_storage.dart';
import '../local/local_database.dart';
import '../models/user.dart';
import '../remote/remote_apis.dart';

class AuthRepository {
  AuthRepository({required this.api, required this.tokens, required this.local});

  static const _userKey = 'current_user';

  final AuthApi api;
  final TokenStorage tokens;
  final LocalDatabase local;

  Future<AppUser?> restoreSession() async {
    final token = await tokens.read();
    if (token == null || token.isEmpty) return null;
    final json = await local.settings.getJson(_userKey);
    return json == null ? null : AppUser.fromJson(json);
  }

  Future<AppUser> login(String email, String password) async {
    final session = await api.login(email: email.trim(), password: password);
    await _persist(session);
    return session.user;
  }

  Future<void> register(
    String fullName,
    String email,
    String phone,
    String password, {
    File? avatar,
  }) async {
    await api.register(
      fullName: fullName.trim(),
      email: email.trim(),
      phone: phone.trim(),
      password: password,
      avatarPath: avatar?.path,
    );
  }

  Future<void> _persist(AuthSession session) async {
    final previous = await local.settings.getJson(_userKey);
    if (previous != null && previous['id'] != session.user.id) {
      await local.clearUserData();
    }
    await tokens.write(session.token);
    await cacheUser(session.user);
  }

  Future<void> cacheUser(AppUser user) => local.settings.setJson(_userKey, user.toJson());

  Future<AppUser> refreshProfile() async {
    final user = await api.me();
    await cacheUser(user);
    return user;
  }

  Future<AppUser> updateProfile(Map<String, dynamic> fields) async {
    final user = await api.updateProfile(fields);
    await cacheUser(user);
    return user;
  }

  Future<AppUser> uploadAvatar(File file) async {
    final user = await api.uploadAvatar(file.path);
    await cacheUser(user);
    return user;
  }

  Future<AppUser> deleteAvatar() async {
    final user = await api.deleteAvatar();
    await cacheUser(user);
    return user;
  }

  Future<void> deleteAccount() async {
    await api.deleteAccount();
    await logout();
  }

  Future<void> changePassword(String current, String next) =>
      api.changePassword(currentPassword: current, newPassword: next);

  Future<void> requestPasswordReset(String email) =>
      api.forgotPassword(email.trim());

  Future<String> verifyResetCode(String email, String code) =>
      api.verifyResetCode(email: email.trim(), code: code);

  Future<void> resetPassword(String resetToken, String newPassword) =>
      api.resetPassword(resetToken: resetToken, newPassword: newPassword);

  Future<void> logout() async {
    await tokens.clear();
    await local.clearUserData();
    await local.settings.remove(_userKey);
  }
}
