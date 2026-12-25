import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

typedef Account = ({String id, String email});

/// Signing in, kept behind an interface so the app runs without it.
abstract class AccountService {
  /// The signed-in account, or null.
  Account? get current;
  Stream<Account?> get changes;

  /// Emails a link that signs the person in. No password is involved.
  Future<void> sendLink(String email);
  Future<void> signOut();
  Future<void> deleteAccount();
}

class SupabaseAccountService implements AccountService {
  SupabaseAccountService._(this.client);
  final SupabaseClient client;

  static const _url = 'https://ovjhpwaraktkrmgpdwyn.supabase.co';
  // Made to be public. It only identifies the project.
  static const _key = 'sb_publishable_3naCZ9vgWpEyVEG4owQeLw_lhRnuzrE';
  static const _appLink = 'lifestreak://login-callback';

  /// Null when signing in can't be offered. Habits work either way.
  static Future<SupabaseAccountService?> open() async {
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

  static Account? _account(User? user) =>
      user == null ? null : (id: user.id, email: user.email ?? '');

  @override
  Account? get current => _account(client.auth.currentUser);

  @override
  Stream<Account?> get changes => client.auth.onAuthStateChange.map(
    (change) => _account(change.session?.user),
  );

  @override
  Future<void> sendLink(String email) => client.auth.signInWithOtp(
    email: email,
    emailRedirectTo: kIsWeb ? Uri.base.origin : _appLink,
  );

  @override
  Future<void> signOut() => client.auth.signOut();

  @override
  Future<void> deleteAccount() async {
    final session = client.auth.currentSession;
    if (session == null) throw StateError('Not signed in');
    // Throws unless the function answers with success.
    await client.functions.invoke(
      'delete-account',
      body: {'token': session.accessToken},
    );
    await client.auth.signOut(scope: SignOutScope.local);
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
      // An expired link arrives here. The person can ask for a new one.
      onError: (Object error) => debugPrint('Sign-in problem: $error'),
    );
    ref.onDispose(changes.cancel);
    return service.current;
  }
}
