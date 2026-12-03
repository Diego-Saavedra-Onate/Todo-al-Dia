import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:atiempo/services/firestore_service.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final FirestoreService _firestoreService = FirestoreService();
  bool _googleInitialized = false;

  Stream<User?> get authStateChanges => _auth.authStateChanges();
  User? get currentUser => _auth.currentUser;

  Future<void> _ensureGoogleInit() async {
    if (!_googleInitialized) {
      await GoogleSignIn.instance.initialize();
      _googleInitialized = true;
    }
  }

  // 1. Registro con Correo y Contraseña
  Future<UserCredential> registerWithEmail({
    required String nombre,
    required String email,
    required String password,
  }) async {
    final cred = await _auth.createUserWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    await cred.user?.updateDisplayName(nombre.trim());
    await cred.user?.reload();
    if (_auth.currentUser != null) {
      await _firestoreService.syncUserProfile(
        _auth.currentUser!,
        customName: nombre.trim(),
      );
    }
    return cred;
  }

  // 2. Inicio de Sesión con Correo y Contraseña
  Future<UserCredential> signInWithEmail({
    required String email,
    required String password,
  }) async {
    final cred = await _auth.signInWithEmailAndPassword(
      email: email.trim(),
      password: password,
    );
    if (cred.user != null) {
      await _firestoreService.syncUserProfile(cred.user!);
    }
    return cred;
  }

  // 3. Inicio de Sesión o Vinculación con Pop-up Nativo de Google
  Future<UserCredential?> signInOrLinkWithGoogle() async {
    await _ensureGoogleInit();
    final GoogleSignInAccount googleUser = await GoogleSignIn.instance
        .authenticate(scopeHint: const ['email', 'profile']);

    final GoogleSignInAuthentication googleAuth = googleUser.authentication;
    final OAuthCredential credential = GoogleAuthProvider.credential(
      idToken: googleAuth.idToken,
    );

    UserCredential userCred;
    if (_auth.currentUser != null) {
      userCred = await _auth.currentUser!.linkWithCredential(credential);
    } else {
      userCred = await _auth.signInWithCredential(credential);
    }

    if (userCred.user != null) {
      // Toma el nombre desde GoogleSignInAccount o desde providerData
      final String? googleName =
          googleUser.displayName ??
          userCred.user!.providerData
              .map((p) => p.displayName)
              .firstWhere(
                (n) => n != null && n.trim().isNotEmpty,
                orElse: () => null,
              );

      if (googleName != null && googleName.trim().isNotEmpty) {
        await userCred.user!.updateDisplayName(googleName.trim());
        await userCred.user!.reload();
      }

      await _firestoreService.syncUserProfile(
        _auth.currentUser ?? userCred.user!,
        customName: googleName,
      );
    }
    return userCred;
  }

  // 4. Inicio de Sesión o Vinculación con Yahoo u Outlook
  Future<UserCredential> signInOrLinkWithOAuth(String providerId) async {
    final provider = OAuthProvider(providerId);
    if (providerId == 'microsoft.com') {
      provider.setCustomParameters({'prompt': 'select_account'});
    }

    UserCredential userCred;
    if (_auth.currentUser != null) {
      userCred = await _auth.currentUser!.linkWithProvider(provider);
    } else {
      userCred = await _auth.signInWithProvider(provider);
    }

    if (userCred.user != null) {
      await _firestoreService.syncUserProfile(userCred.user!);
    }
    return userCred;
  }

  // Actualizar nombre visible
  Future<void> updateDisplayName(String newName) async {
    final user = _auth.currentUser;
    if (user == null) return;
    await user.updateDisplayName(newName.trim());
    await user.reload();
    await _firestoreService.updateUserFields(user.uid, {
      'nombre': newName.trim(),
    });
  }

  // Actualizar URL o Base64 de foto de perfil
  Future<void> updatePhotoUrl(String photoUrl) async {
    final user = _auth.currentUser;
    if (user == null) return;
    if (!photoUrl.startsWith('data:image')) {
      await user.updatePhotoURL(photoUrl);
      await user.reload();
    }
    await _firestoreService.updateUserFields(user.uid, {'photoUrl': photoUrl});
  }

  // Actualizar correo electrónico (envía verificación al nuevo correo)
  Future<void> updateEmail(String newEmail) async {
    final user = _auth.currentUser;
    if (user == null) return;
    await user.verifyBeforeUpdateEmail(newEmail.trim());
  }

  // Actualizar o establecer contraseña
  Future<void> updatePassword(String newPassword) async {
    final user = _auth.currentUser;
    if (user == null) return;
    await user.updatePassword(newPassword);
  }

  // Reautenticar con contraseña (necesario antes de cambios sensibles)
  Future<void> reauthenticateWithPassword(String password) async {
    final user = _auth.currentUser;
    if (user == null || user.email == null) return;
    final cred = EmailAuthProvider.credential(
      email: user.email!,
      password: password,
    );
    await user.reauthenticateWithCredential(cred);
  }

  // Desvincular un proveedor (ej. 'google.com', 'yahoo.com', 'microsoft.com')
  Future<void> unlinkProvider(String providerId) async {
    final user = _auth.currentUser;
    if (user == null) return;
    await user.unlink(providerId);
    await user.reload();
    if (_auth.currentUser != null) {
      await _firestoreService.syncUserProfile(_auth.currentUser!);
    }
  }

  // Cerrar Sesión
  Future<void> signOut() async {
    try {
      await _ensureGoogleInit();
      await GoogleSignIn.instance.signOut();
    } catch (_) {}
    await _auth.signOut();
  }
}
