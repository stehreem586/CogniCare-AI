import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../../../core/constants/firestore_constants.dart';
import '../../../../core/constants/role_constants.dart';
import '../../../../core/errors/app_exception.dart';
import '../models/app_user.dart';
import 'user_remote_data_source.dart';

abstract class AuthRemoteDataSource {
  Future<AppUser?> signInWithEmail({
    required String email,
    required String password,
  });

  Future<AppUser?> signUpWithEmail({
    required String email,
    required String password,
    required String name,
    required String role,
    String? phone,
  });

  Future<void> sendEmailVerification();

  Future<void> signOut();

  Future<void> resetPassword({required String email});

  User? get currentUser;

  Stream<User?> get authStateChanges;
}

class AuthRemoteDataSourceImpl implements AuthRemoteDataSource {
  final FirebaseAuth? _customFirebaseAuth;
  final FirebaseFirestore? _customFirestore;
  final UserRemoteDataSource _userRemoteDataSource;

  AuthRemoteDataSourceImpl({
    FirebaseAuth? firebaseAuth,
    FirebaseFirestore? firestore,
    UserRemoteDataSource? userRemoteDataSource,
  }) : _customFirebaseAuth = firebaseAuth,
       _customFirestore = firestore,
       _userRemoteDataSource =
           userRemoteDataSource ?? UserRemoteDataSourceImpl();

  FirebaseAuth get _firebaseAuth => _customFirebaseAuth ?? FirebaseAuth.instance;
  FirebaseFirestore get _firestore =>
      _customFirestore ?? FirebaseFirestore.instance;

  @override
  User? get currentUser => _firebaseAuth.currentUser;

  @override
  Stream<User?> get authStateChanges => _firebaseAuth.authStateChanges();

  @override
  Future<AppUser?> signInWithEmail({
    required String email,
    required String password,
  }) async {
    try {
      final normalizedEmail = email.trim().toLowerCase();
      final credential = await _firebaseAuth.signInWithEmailAndPassword(
        email: normalizedEmail,
        password: password,
      );

      final firebaseUser = credential.user;
      if (firebaseUser == null) {
        throw const AppException('Authentication failed. User is null.');
      }

      final appUser = await _userRemoteDataSource.getUserById(firebaseUser.uid);
      if (appUser != null) return appUser;

      // Repair accounts that exist in Firebase Auth but whose Firestore
      // profile was never created (e.g. the app was closed during sign-up).
      // The role chosen at sign-up is recovered from userLookup; when it
      // cannot be found the safest role (patient) is used.
      var repairedRole = RoleConstants.patient;
      try {
        final lookupDoc = await _firestore
            .collection(FirestoreConstants.userLookupCollection)
            .doc(normalizedEmail)
            .get();
        final data = lookupDoc.data();
        if (data != null &&
            data[FirestoreConstants.fieldUid] == firebaseUser.uid) {
          final storedRole = data[FirestoreConstants.fieldRole] as String?;
          if (storedRole == RoleConstants.caregiver ||
              storedRole == RoleConstants.patient) {
            repairedRole = storedRole!;
          }
        }
      } catch (_) {
        // Lookup is best effort; fall back to the default role.
      }

      final displayName = (firebaseUser.displayName ?? '').trim();
      final repairedUser = AppUser(
        uid: firebaseUser.uid,
        email: firebaseUser.email ?? normalizedEmail,
        name: displayName.isNotEmpty ? displayName : 'CogniCare User',
        role: repairedRole,
        createdAt: DateTime.now(),
      );
      await _userRemoteDataSource.createUserProfile(repairedUser);
      return repairedUser;
    } catch (e) {
      throw AppException.fromFirebaseException(e);
    }
  }

  @override
  Future<AppUser?> signUpWithEmail({
    required String email,
    required String password,
    required String name,
    required String role,
    String? phone,
  }) async {
    if (role != RoleConstants.patient && role != RoleConstants.caregiver) {
      throw const AppException('Invalid account type selected.');
    }

    User? createdUser;
    try {
      final normalizedEmail = email.trim().toLowerCase();
      final credential = await _firebaseAuth.createUserWithEmailAndPassword(
        email: normalizedEmail,
        password: password,
      );

      final firebaseUser = credential.user;
      if (firebaseUser == null) {
        throw const AppException('Account creation failed. User is null.');
      }
      createdUser = firebaseUser;

      final appUser = AppUser(
        uid: firebaseUser.uid,
        email: normalizedEmail,
        name: name.trim(),
        role: role,
        phone: phone?.trim(),
        createdAt: DateTime.now(),
      );

      // Create the Firestore profile (including phone) in a single write.
      await _userRemoteDataSource.createUserProfile(appUser);

      // Non-critical steps must never fail the whole sign-up.
      try {
        await firebaseUser.updateDisplayName(name.trim());
        await firebaseUser.sendEmailVerification();
      } catch (_) {}

      return appUser;
    } catch (e) {
      // Roll back the half-created account so the email is not left stuck in
      // Firebase Auth without a profile.
      try {
        await createdUser?.delete();
      } catch (_) {}
      throw AppException.fromFirebaseException(e);
    }
  }

  @override
  Future<void> sendEmailVerification() async {
    try {
      await _firebaseAuth.currentUser?.sendEmailVerification();
    } catch (e) {
      throw AppException.fromFirebaseException(e);
    }
  }

  @override
  Future<void> signOut() async {
    try {
      await _firebaseAuth.signOut();
    } catch (e) {
      throw AppException.fromFirebaseException(e);
    }
  }

  @override
  Future<void> resetPassword({required String email}) async {
    final normalizedEmail = email.trim().toLowerCase();
    try {
      final lookupDoc = await _firestore
          .collection(FirestoreConstants.userLookupCollection)
          .doc(normalizedEmail)
          .get();

      if (!lookupDoc.exists) {
        throw const AppException(
          'No registered account found with this email address.',
          code: 'user-not-found',
        );
      }

      await _firebaseAuth.sendPasswordResetEmail(email: normalizedEmail);
    } on FirebaseAuthException catch (e) {
      if (e.code == 'user-not-found') {
        throw const AppException(
          'No registered account found with this email address.',
          code: 'user-not-found',
        );
      }
      throw AppException.fromFirebaseException(e);
    } catch (e) {
      throw AppException.fromFirebaseException(e);
    }
  }
}
