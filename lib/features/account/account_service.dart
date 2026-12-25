import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

/// Signing in, kept behind an interface so the app runs without it.
abstract class AccountService {
  /// The signed-in person's email, or null.
  String? get email;
  Stream<String?> get emailChanges;

  /// Emails a link that signs the person in. No password is involved.
  Future<void> sendLink(String email);
  Future<void> signOut();
  Future<void> deleteAccount();
}

class SupabaseAccountService implements AccountService {
  SupabaseAccountService._(this._client);
  final SupabaseClient _client;

  static const _url = 'https://ovjhpwaraktkrmgpdwyn.supabase.co';
  // Made to be public. It only identifies the project.
  static const _key = 'sb_publishable_3naCZ9vgWpEyVEG4owQeLw_lhRnuzrE';
  static const _appLink = 'lifestreak://login-callback';

  /// Null when signing in can't be offered. Habits work either way.
  static Future<AccountService?> open() async {
    try {
      final supabase = await Supabase.initialize(
        url: _url,
        publishableKey: _key,
        authOptions: const FlutterAuthClientOptions(
          authFlowType: kIsWeb ? AuthFlowType.implicit : AuthFlowType.pkce,
        ),
      );
      return SupabaseAccountService._(supabase.client);
    } catch (error) {
      debugPrint('Accounts are unavailable: $error');
      return null;
    }
  }

  @override
  String? get email => _client.auth.currentUser?.email;

  @override
  Stream<String?> get emailChanges => _client.auth.onAuthStateChange.map(
    (change) => change.session?.user.email,
  );

  @override
  Future<void> sendLink(String email) => _client.auth.signInWithOtp(
    email: email,
    emailRedirectTo: kIsWeb ? Uri.base.origin : _appLink,
  );

  @override
  Future<void> signOut() => _client.auth.signOut();

  @override
  Future<void> deleteAccount() async {
    final session = _client.auth.currentSession;
    if (session == null) throw StateError('Not signed in');
    // Throws unless the function answers with success.
    await _client.functions.invoke(
      'delete-account',
      body: {'token': session.accessToken},
    );
    await _client.auth.signOut(scope: SignOutScope.local);
  }
}

/// Replaced in main(). Null hides everything about accounts.
final accountServiceProvider = Provider<AccountService?>((ref) => null);

/// The signed-in email, or null.
final accountEmailProvider = NotifierProvider<AccountEmail, String?>(
  AccountEmail.new,
);

class AccountEmail extends Notifier<String?> {
  @override
  String? build() {
    final service = ref.watch(accountServiceProvider);
    if (service == null) return null;
    final changes = service.emailChanges.listen(
      (email) => state = email,
      // An expired link arrives here. The person can ask for a new one.
      onError: (Object error) => debugPrint('Sign-in problem: $error'),
    );
    ref.onDispose(changes.cancel);
    return service.email;
  }
}
