import '../pro/shop.dart';
import '../reminders/reminder_service.dart';

/// Set for the browser preview, which offers made-up habits to look around.
const isPreview = bool.fromEnvironment('PREVIEW');

/// Lets the preview show buying Pro, without a store or money.
class PretendShop implements Shop {
  bool _owned = false;

  @override
  Stream<void> get changes => const Stream.empty();
  @override
  Future<String?> price() async => r'US$14.99';
  @override
  Future<bool> owned() async => _owned;
  @override
  Future<BuyResult> buy() async {
    _owned = true;
    return BuyResult.bought;
  }

  @override
  Future<bool> restore() async => _owned;
  @override
  bool get canManage => false;
  @override
  Future<void> manage() async {}
}

/// Lets the preview show the reminder settings. Nothing is ever sent.
class PretendReminders implements ReminderService {
  @override
  Future<bool> allow() async => true;
  @override
  Future<void> schedule(List<DateTime> times) async {}
}
