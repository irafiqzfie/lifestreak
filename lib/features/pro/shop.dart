import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';
import 'package:in_app_purchase_storekit/store_kit_2_wrappers.dart';

/// How buying ended. Waiting means someone else, such as a parent, still has
/// to approve it.
enum BuyResult { bought, cancelled, waiting }

/// Where Pro is sold.
abstract class Shop {
  /// The yearly price in the person's own currency, or null when the shop
  /// can't be reached.
  Future<String?> price();

  /// Whether Pro is paid for right now.
  Future<bool> owned();

  /// Fires when something was bought, renewed or approved.
  Stream<void> get changes;

  Future<BuyResult> buy();

  /// Looks for an earlier purchase made with the same store account.
  Future<bool> restore();

  /// Whether [manage] can open the store's own page for cancelling.
  bool get canManage;
  Future<void> manage();
}

/// The App Store or Google Play.
class PhoneShop implements Shop {
  PhoneShop._() {
    _store.purchaseStream.listen(
      _onPurchases,
      onError: (Object error) => debugPrint('Purchases failed: $error'),
    );
  }

  /// The name of the yearly plan in both stores.
  static const productId = 'lifestreak_pro_yearly';

  /// Null where nothing can be sold, such as in a browser.
  static Shop? open() =>
      !kIsWeb &&
          const {
            TargetPlatform.iOS,
            TargetPlatform.android,
          }.contains(defaultTargetPlatform)
      ? PhoneShop._()
      : null;

  final _store = InAppPurchase.instance;
  final _changes = StreamController<void>.broadcast();
  ProductDetails? _plan;
  Completer<BuyResult>? _buying;

  static bool get _isApple => defaultTargetPlatform == TargetPlatform.iOS;

  @override
  Stream<void> get changes => _changes.stream;

  void _finish(BuyResult result) {
    if (_buying?.isCompleted == false) _buying!.complete(result);
  }

  /// Tells Apple that every purchase so far has arrived. One that it still
  /// waits for, such as after a crash, would stop the next.
  Future<void> _confirmAll() async {
    for (final purchase in await SK2Transaction.unfinishedTransactions()) {
      if (purchase.productId == productId) {
        await SK2Transaction.finish(int.parse(purchase.id));
      }
    }
  }

  Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    for (final purchase in purchases) {
      // Until the store hears that a purchase arrived, it can't be repeated,
      // and Google refunds it.
      if (purchase.pendingCompletePurchase) {
        try {
          await (_isApple ? _confirmAll() : _store.completePurchase(purchase));
        } catch (error) {
          debugPrint('A purchase could not be confirmed: $error');
        }
      }
      switch (purchase.status) {
        case PurchaseStatus.purchased || PurchaseStatus.restored:
          _changes.add(null);
          _finish(BuyResult.bought);
        case PurchaseStatus.pending:
          _finish(BuyResult.waiting);
        case PurchaseStatus.canceled:
          _finish(BuyResult.cancelled);
        case PurchaseStatus.error:
          if (_buying?.isCompleted == false) {
            _buying!.completeError(purchase.error ?? 'unknown');
          }
      }
    }
  }

  Future<ProductDetails?> _load() async {
    if (!await _store.isAvailable()) return null;
    final found = await _store.queryProductDetails({productId});
    if (found.error case final error?) debugPrint('No price: $error');
    return _plan = found.productDetails.firstOrNull;
  }

  @override
  Future<String?> price() async => (await _load())?.price;

  @override
  Future<bool> owned() async {
    if (_isApple) {
      final active = await SK2Transaction.currentEntitlements();
      return active.any((purchase) => purchase.productId == productId);
    }
    final past = await _store
        .getPlatformAddition<InAppPurchaseAndroidPlatformAddition>()
        .queryPastPurchases();
    if (past.error case final error?) throw error;
    return past.pastPurchases.any(
      (purchase) =>
          purchase.productID == productId &&
          purchase.status != PurchaseStatus.pending,
    );
  }

  @override
  Future<BuyResult> buy() async {
    final plan = _plan ?? await _load();
    if (plan == null) throw StateError('The plan is not for sale');
    if (_isApple) await _confirmAll();
    final buying = _buying = Completer<BuyResult>();
    try {
      final started = await _store.buyNonConsumable(
        purchaseParam: PurchaseParam(productDetails: plan),
      );
      if (!started) throw StateError('The store did not open');
    } catch (_) {
      _buying = null;
      rethrow;
    }
    return buying.future;
  }

  @override
  Future<bool> restore() async {
    // Asks for the Apple password, so only when the person taps for it.
    if (_isApple) await AppStore().sync();
    return owned();
  }

  @override
  bool get canManage => _isApple;

  @override
  Future<void> manage() => AppStore().showManageSubscriptions();
}

/// Replaced in main(). Null where nothing can be sold.
final shopProvider = Provider<Shop?>((ref) => null);
