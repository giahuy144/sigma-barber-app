// TODO (TV1): Kế thừa ChangeNotifier - Phiên đăng nhập, thông tin tài khoản, phân quyền Admin/Customer.
import 'package:flutter/foundation.dart';
import '../data/models/user_model.dart';
import '../data/repositories/auth_repository.dart';

class AuthViewModel extends ChangeNotifier {
  AuthViewModel(this._repo);
  final AuthRepository _repo;

  UserModel? user;
  bool isAdmin = false;
  bool isLoading = false;
  String? error;

  Future<bool> _run(Future<void> Function() action) async {
    isLoading = true;
    error = null;
    notifyListeners();
    try {
      await action();
      return true;
    } catch (e) {
      error = e.toString().replaceFirst('Exception: ', '');
      return false;
    } finally {
      isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _setUser(UserModel? u) async {
    user = u;
    isAdmin = u != null && await _repo.isAdmin(u.uid);
  }

  Future<bool> loadSession() =>
      _run(() async => _setUser(await _repo.getCurrentUser()));

  Future<bool> signIn(String email, String password) =>
      _run(() async => _setUser(await _repo.signIn(email, password)));

  Future<bool> register(
          String name, String phone, String email, String password) =>
      _run(() async =>
          _setUser(await _repo.register(name, phone, email, password)));

  Future<bool> updateProfile(String name, String phone) => _run(() async {
        await _repo.updateProfile(name, phone);
        user = await _repo.getCurrentUser();
      });

  Future<bool> resetPassword(String email) =>
      _run(() => _repo.sendPasswordReset(email));

  Future<bool> signOut() => _run(() async {
        await _repo.signOut();
        await _setUser(null);
      });
}
