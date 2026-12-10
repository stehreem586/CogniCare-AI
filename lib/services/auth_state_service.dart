import 'package:firebase_auth/firebase_auth.dart';
import '../features/caregiver/data/datasources/caregiver_remote_data_source.dart';
import '../features/authentication/data/models/app_user.dart';
import '../features/authentication/domain/repositories/auth_repository.dart';
import '../features/authentication/data/repositories/auth_repository_impl.dart';
import '../features/life_story/data/datasources/memory_remote_data_source.dart';

/// Holds the signed-in user's profile for the whole app.
///
/// It is also the one place that ends a session: [setCurrentUser] with a
/// different account (or null) and [logout] clear every cached piece of
/// patient data, so nothing from the previous account or patient survives
/// a sign-in, sign-out or account switch.
class AuthStateService {
  final AuthRepository _authRepository;
  AppUser? _currentUserProfile;

  AuthStateService({AuthRepository? authRepository})
      : _authRepository = authRepository ?? AuthRepositoryImpl();

  static final AuthStateService instance = AuthStateService();

  User? get currentFirebaseUser => FirebaseAuth.instance.currentUser;
  AppUser? get currentUserProfile => _currentUserProfile;
  bool get isAuthenticated => currentFirebaseUser != null;

  Stream<User?> get authStateChanges => _authRepository.authStateChanges;

  Future<AppUser?> loadCurrentUser() async {
    setCurrentUser(await _authRepository.getCurrentUser());
    return _currentUserProfile;
  }

  void setCurrentUser(AppUser? user) {
    if (user?.uid != _currentUserProfile?.uid) clearPatientCaches();
    _currentUserProfile = user;
  }

  /// Signs out and clears all cached user and patient state.
  Future<void> logout() async {
    await _authRepository.signOut();
    setCurrentUser(null);
    clearPatientCaches();
  }

  /// Drops every app-wide cache that holds patient data.
  static void clearPatientCaches() {
    MemoryRemoteDataSourceImpl.clearCache();
    CaregiverRemoteDataSourceImpl.clearLinkedCache();
  }
}
