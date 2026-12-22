// TODO (TV1): Giao tiếp trực tiếp với Firebase - signIn, register, isAdmin (kiểm tra admins/<uid>), updateProfile, signOut.
import '../models/user_model.dart';

/// Chủ sở hữu: TV1. Lỗi được ném ra dạng Exception kèm thông báo.
abstract class AuthRepository {
  Future<UserModel?> getCurrentUser();
  Future<UserModel> signIn(String email, String password);
  Future<UserModel> register(
      String fullName, String phone, String email, String password);
  Future<bool> isAdmin(String uid);
  Future<void> updateProfile(String fullName, String phone);
  Future<void> sendPasswordReset(String email);
  Future<void> signOut();
}
