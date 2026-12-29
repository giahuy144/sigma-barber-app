import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

import '../../models/user_model.dart';
import '../auth_repository.dart';

class FirebaseAuthRepository implements AuthRepository {
  FirebaseAuthRepository({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _firestore = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _firestore;

  @override
  Future<UserModel?> getCurrentUser() async {
    final credential = _auth.currentUser;
    if (credential == null) return null;
    return _readUser(credential);
  }

  @override
  Future<UserModel> signIn(String email, String password) async {
    try {
      final credential = await _auth.signInWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      return await _readUser(credential.user!);
    } on FirebaseAuthException catch (error) {
      throw Exception(_authError(error));
    }
  }

  @override
  Future<UserModel> register(
    String fullName,
    String phone,
    String email,
    String password,
  ) async {
    try {
      final credential = await _auth.createUserWithEmailAndPassword(
        email: email.trim(),
        password: password,
      );
      final firebaseUser = credential.user!;
      await firebaseUser.updateDisplayName(fullName.trim());

      final user = UserModel(
        uid: firebaseUser.uid,
        fullName: fullName.trim(),
        phone: phone.trim(),
        email: firebaseUser.email ?? email.trim(),
      );
      await _firestore.collection('users').doc(user.uid).set({
        ...user.toMap(),
        'createdAt': FieldValue.serverTimestamp(),
      });
      return user;
    } on FirebaseAuthException catch (error) {
      throw Exception(_authError(error));
    } on FirebaseException catch (error) {
      throw Exception(error.message ?? 'Không thể lưu hồ sơ người dùng.');
    }
  }

  @override
  Future<bool> isAdmin(String uid) async {
    final document = await _firestore.collection('admins').doc(uid).get();
    return document.exists;
  }

  @override
  Future<void> updateProfile(String fullName, String phone) async {
    final firebaseUser = _auth.currentUser;
    if (firebaseUser == null) {
      throw Exception('Chưa đăng nhập.');
    }
    await firebaseUser.updateDisplayName(fullName.trim());
    await _firestore.collection('users').doc(firebaseUser.uid).set(
      {
        'fullName': fullName.trim(),
        'phone': phone.trim(),
        'email': firebaseUser.email ?? '',
      },
      SetOptions(merge: true),
    );
  }

  @override
  Future<void> sendPasswordReset(String email) async {
    try {
      await _auth.sendPasswordResetEmail(email: email.trim());
    } on FirebaseAuthException catch (error) {
      throw Exception(_authError(error));
    }
  }

  @override
  Future<void> signOut() async => await _auth.signOut();

  Future<UserModel> _readUser(User firebaseUser) async {
    final document =
        await _firestore.collection('users').doc(firebaseUser.uid).get();
    if (document.exists) {
      final data = document.data();
      if (data != null) {
        return UserModel.fromMap(firebaseUser.uid, data);
      }
    }
    return UserModel(
      uid: firebaseUser.uid,
      fullName: firebaseUser.displayName ?? '',
      phone: '',
      email: firebaseUser.email ?? '',
    );
  }

  String _authError(FirebaseAuthException error) {
    switch (error.code) {
      case 'invalid-email':
        return 'Email không hợp lệ.';
      case 'user-disabled':
        return 'Tài khoản đã bị vô hiệu hóa.';
      case 'user-not-found':
        return 'Không tìm thấy tài khoản với email này.';
      case 'wrong-password':
      case 'invalid-credential':
        return 'Email hoặc mật khẩu không đúng.';
      case 'email-already-in-use':
        return 'Email đã được sử dụng.';
      case 'weak-password':
        return 'Mật khẩu phải có ít nhất 6 ký tự.';
      case 'too-many-requests':
        return 'Quá nhiều yêu cầu. Vui lòng thử lại sau.';
      default:
        return error.message ?? 'Không thể kết nối Firebase Authentication.';
    }
  }
}
