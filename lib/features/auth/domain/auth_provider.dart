import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:google_sign_in/google_sign_in.dart';
import '../../../main.dart';

final firebaseAuthProvider = Provider<FirebaseAuth?>((ref) {
  final initialized = ref.watch(firebaseInitializedProvider);
  return initialized ? FirebaseAuth.instance : null;
});

final googleSignInProvider = Provider<GoogleSignIn>(
  (_) => GoogleSignIn(),
);

final authStateProvider = StreamProvider<User?>((ref) {
  final auth = ref.watch(firebaseAuthProvider);
  if (auth == null) return Stream.value(null);
  return auth.authStateChanges();
});

class AuthService {
  final FirebaseAuth? _auth;
  final GoogleSignIn _googleSignIn;

  AuthService(this._auth, this._googleSignIn);

  bool get isAvailable => _auth != null;

  Future<void> signInWithEmail(String email, String password) async {
    if (_auth == null) throw Exception('Firebase not configured');
    await _auth.signInWithEmailAndPassword(email: email, password: password);
  }

  Future<void> registerWithEmail(String email, String password) async {
    if (_auth == null) throw Exception('Firebase not configured');
    await _auth.createUserWithEmailAndPassword(email: email, password: password);
  }

  Future<UserCredential> signInWithGoogle() async {
    if (_auth == null) throw Exception('Firebase not configured');
    final googleUser = await _googleSignIn.signIn();
    if (googleUser == null) throw Exception('Sign in cancelled');
    final googleAuth = await googleUser.authentication;
    final credential = GoogleAuthProvider.credential(
      accessToken: googleAuth.accessToken,
      idToken: googleAuth.idToken,
    );
    return _auth.signInWithCredential(credential);
  }

  Future<void> signOut() async {
    await _googleSignIn.signOut();
    await _auth?.signOut();
  }

  Future<void> sendPasswordReset(String email) async {
    if (_auth == null) throw Exception('Firebase not configured');
    await _auth.sendPasswordResetEmail(email: email);
  }
}

final authServiceProvider = Provider<AuthService>(
  (ref) => AuthService(
    ref.watch(firebaseAuthProvider),
    ref.watch(googleSignInProvider),
  ),
);
