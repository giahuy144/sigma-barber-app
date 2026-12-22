// TODO (TV1): Model User (Firestore <-> Dart), chốt Ngày 1-2.
// Trường: uid, fullName, phone, email, createdAt (KHÔNG có role; Admin xác định qua collection admins/<uid>).
class UserModel {
  final String uid, fullName, phone, email;

  const UserModel(
      {required this.uid,
      required this.fullName,
      required this.phone,
      required this.email});

  factory UserModel.fromMap(String uid, Map<String, dynamic> m) => UserModel(
        uid: uid,
        fullName: m['fullName'] ?? '',
        phone: m['phone'] ?? '',
        email: m['email'] ?? '',
      );

  // createdAt do AuthRepository ghi bằng serverTimestamp. Không có role.
  Map<String, dynamic> toMap() =>
      {'uid': uid, 'fullName': fullName, 'phone': phone, 'email': email};
}
