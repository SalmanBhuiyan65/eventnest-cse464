import 'dart:async';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/app_user.dart';
import '../utils/app_exception.dart';

/// Abstraction for authentication and user profile operations.
abstract class AuthService {
  Stream<String?> get authStateChanges;
  String? get currentUserId;
  String? get currentUserEmail;

  Stream<AppUser?> watchProfile(String uid);
  Future<AppUser?> getProfile(String uid);

  Future<void> register({
    required String name,
    required String email,
    required String password,
  });

  Future<void> login({
    required String email,
    required String password,
  });

  Future<void> logout();
}

/// Firebase Authentication + Cloud Firestore implementation of [AuthService].
class FirebaseAuthService implements AuthService {
  FirebaseAuthService({
    FirebaseAuth? auth,
    FirebaseFirestore? firestore,
  })  : _auth = auth ?? FirebaseAuth.instance,
        _db = firestore ?? FirebaseFirestore.instance;

  final FirebaseAuth _auth;
  final FirebaseFirestore _db;

  @override
  Stream<String?> get authStateChanges =>
      _auth.authStateChanges().map((user) => user?.uid);

  @override
  String? get currentUserId => _auth.currentUser?.uid;

  @override
  String? get currentUserEmail => _auth.currentUser?.email;

  @override
  Stream<AppUser?> watchProfile(String uid) {
    return _db.collection('users').doc(uid).snapshots().map((snap) {
      if (!snap.exists || snap.data() == null) return null;
      return _fromDoc(snap.id, snap.data()!);
    });
  }

  @override
  Future<AppUser?> getProfile(String uid) async {
    final snap = await _db.collection('users').doc(uid).get();
    if (!snap.exists || snap.data() == null) return null;
    return _fromDoc(snap.id, snap.data()!);
  }

  @override
  Future<void> register({
    required String name,
    required String email,
    required String password,
  }) async {
    final cleanName = name.trim();
    final cleanEmail = email.trim().toLowerCase();
    final credential = await _auth.createUserWithEmailAndPassword(
      email: cleanEmail,
      password: password,
    );
    final user = credential.user;
    if (user == null) {
      throw const AppException('Account creation failed. Please try again.');
    }
    await _db.collection('users').doc(user.uid).set({
      'name': cleanName,
      'email': cleanEmail,
      'createdAt': FieldValue.serverTimestamp(),
      'attendedCount': 0,
    });
  }

  @override
  Future<void> login({
    required String email,
    required String password,
  }) async {
    await _auth.signInWithEmailAndPassword(
      email: email.trim().toLowerCase(),
      password: password,
    );
  }

  @override
  Future<void> logout() => _auth.signOut();

  static AppUser _fromDoc(String uid, Map<String, dynamic> data) {
    final ts = data['createdAt'];
    return AppUser(
      uid: uid,
      name: (data['name'] ?? '').toString(),
      email: (data['email'] ?? '').toString(),
      attendedCount: (data['attendedCount'] as num?)?.toInt() ?? 0,
      createdAt: ts is Timestamp ? ts.toDate() : null,
    );
  }
}
