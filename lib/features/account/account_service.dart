import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../firebase_config.dart';
import '../friends/friends_remote.dart';
import '../sync/sync_remote.dart';

typedef Account = ({String id, String email});

/// A reason the person can do something about.
enum AccountProblem implements Exception {
  wrongDetails,
  emailTaken,
  weakPassword,
  tooManyTries,

  /// They closed Apple's window. Nothing needs to be said about it.
  cancelled,
  offline,
  other,
}

/// Signing in, kept behind an interface so the app runs without it.
///
/// Everything here throws an [AccountProblem] when it doesn't work.
abstract class AccountService {
  /// The signed-in account, or null.
  Account? get current;
  Stream<Account?> get changes;

  Future<void> signIn(String email, String password);
  Future<void> create(String email, String password);

  /// Whether signing in with Apple can be offered here.
  bool get offersApple;

  /// Whether the signed-in account uses Sign in with Apple.
  bool get usesApple;

  /// Signs in with Apple. The first time, this makes the account.
  Future<void> signInWithApple();

  /// Emails a link for choosing a new password.
  Future<void> resetPassword(String email);
  Future<void> signOut();

  /// Deletes the account and every habit in it. When it [usesApple], Apple
  /// asks who they are and the password isn't needed.
  Future<void> deleteAccount(String? password);
}

/// Off until Lifestreak is in the paid Apple Developer Program: without it, an
/// app can't be given this ability. The README says how to switch it on.
const _appleIsSetUp = bool.fromEnvironment('APPLE_SIGN_IN');

class FirebaseAccountService implements AccountService {
  FirebaseAccountService._(this._auth, this.database);
  final FirebaseAuth _auth;
  final FirebaseFirestore database;

  /// Null when signing in can't be offered. Habits work either way.
  static Future<FirebaseAccountService?> open() async {
    final options = firebaseOptions;
    if (options == null) return null;
    try {
      await Firebase.initializeApp(options: options);
      final auth = FirebaseAuth.instance;
      final database = FirebaseFirestore.instance;
      // The app keeps its own copy and its own list of unsent changes.
      database.settings = const Settings(persistenceEnabled: false);
      if (useEmulator) {
        await auth.useAuthEmulator('localhost', 9099);
        database.useFirestoreEmulator('localhost', 8080);
      }
      // Waits for a saved sign-in to be restored.
      await auth.authStateChanges().first.timeout(const Duration(seconds: 5));
      return FirebaseAccountService._(auth, database);
    } catch (error) {
      debugPrint('Accounts are unavailable: $error');
      return null;
    }
  }

  static Account? _account(User? user) =>
      user == null ? null : (id: user.uid, email: user.email ?? '');

  static Future<void> _try(Future<void> Function() action) async {
    try {
      await action();
    } on FirebaseException catch (error) {
      debugPrint('Account problem: ${error.code}');
      throw switch (error.code) {
        'invalid-credential' ||
        'wrong-password' ||
        'user-not-found' ||
        'user-disabled' ||
        'INVALID_LOGIN_CREDENTIALS' ||
        'invalid-email' => AccountProblem.wrongDetails,
        'email-already-in-use' ||
        'account-exists-with-different-credential' => AccountProblem.emailTaken,
        'weak-password' ||
        'password-does-not-meet-requirements' => AccountProblem.weakPassword,
        'too-many-requests' => AccountProblem.tooManyTries,
        'canceled' => AccountProblem.cancelled,
        'network-request-failed' || 'unavailable' => AccountProblem.offline,
        _ => AccountProblem.other,
      };
    } on TimeoutException {
      throw AccountProblem.offline;
    }
  }

  @override
  Account? get current => _account(_auth.currentUser);

  @override
  Stream<Account?> get changes => _auth.authStateChanges().map(_account);

  @override
  Future<void> signIn(String email, String password) => _try(
    () => _auth.signInWithEmailAndPassword(email: email, password: password),
  );

  @override
  Future<void> create(String email, String password) => _try(
    () =>
        _auth.createUserWithEmailAndPassword(email: email, password: password),
  );

  // Asks for the email address only. Friends see a name typed in the app.
  static AppleAuthProvider get _apple => AppleAuthProvider()..addScope('email');

  /// Like [_try], but nobody typed a password that could be wrong.
  static Future<void> _tryApple(Future<void> Function() action) async {
    try {
      await _try(action);
    } on AccountProblem catch (problem) {
      throw problem == AccountProblem.wrongDetails
          ? AccountProblem.other
          : problem;
    }
  }

  @override
  bool get offersApple =>
      _appleIsSetUp && !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;

  @override
  bool get usesApple =>
      _auth.currentUser?.providerData.any(
        (way) => way.providerId == AppleAuthProvider.PROVIDER_ID,
      ) ??
      false;

  @override
  Future<void> signInWithApple() =>
      _tryApple(() => _auth.signInWithProvider(_apple));

  @override
  Future<void> resetPassword(String email) => _try(() async {
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (error) {
      // Doesn't reveal who has an account.
      if (error.code != 'user-not-found') rethrow;
    }
  });

  @override
  Future<void> signOut() => _try(_auth.signOut);

  @override
  Future<void> deleteAccount(String? password) =>
      usesApple ? _tryApple(_deleteWithApple) : _try(() => _delete(password!));

  // Firebase only deletes an account soon after someone proved it is theirs.
  // Asking first also means a wrong answer deletes nothing.
  Future<void> _delete(String password) async {
    final user = _auth.currentUser;
    if (user == null) throw AccountProblem.other;
    await user.reauthenticateWithCredential(
      EmailAuthProvider.credential(email: user.email!, password: password),
    );
    await _eraseData(user);
    await user.delete();
  }

  Future<void> _deleteWithApple() async {
    final user = _auth.currentUser;
    if (user == null) throw AccountProblem.other;
    final proof = await user.reauthenticateWithProvider(_apple);
    await _eraseData(user);
    // Apple wants to hear that Lifestreak lets go of the account. If that
    // fails, the account is still deleted, as they asked.
    try {
      final code = proof.additionalUserInfo?.authorizationCode;
      if (code == null) throw StateError('no code from Apple');
      await _auth.revokeTokenWithAuthorizationCode(code);
    } catch (error) {
      debugPrint('Apple was not told about the deletion: $error');
    }
    await user.delete();
  }

  Future<void> _eraseData(User user) async {
    await FirebaseFriendsRemote(database).eraseAll(user.uid);
    await FirebaseSyncRemote(database).erase(user.uid);
  }
}

/// Replaced in main(). Null hides everything about accounts.
final accountServiceProvider = Provider<AccountService?>((ref) => null);

/// The signed-in account, or null.
final accountProvider = NotifierProvider<CurrentAccount, Account?>(
  CurrentAccount.new,
);

class CurrentAccount extends Notifier<Account?> {
  @override
  Account? build() {
    final service = ref.watch(accountServiceProvider);
    if (service == null) return null;
    final changes = service.changes.listen(
      (account) => state = account,
      onError: (Object error) => debugPrint('Sign-in problem: $error'),
    );
    ref.onDispose(changes.cancel);
    return service.current;
  }
}
