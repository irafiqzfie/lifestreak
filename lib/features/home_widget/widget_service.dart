import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Ticks made on the widget: `<day number>|<habit id>`, and whether the habit
/// was marked done or not done.
typedef Taps = Map<String, bool>;

/// Reaches the widgets on the Home Screen.
abstract class WidgetService {
  /// What was tapped on the widget since the last [show].
  Future<Taps> taps();

  /// Shows [picture] on every widget. The taps in [handled] are part of it by
  /// now, so the widget can forget them.
  Future<void> show(String picture, Taps handled);
}

class PhoneWidgetService implements WidgetService {
  const PhoneWidgetService();
  static const _channel = MethodChannel('lifestreak/widget');

  /// Null where there are no widgets. So far only iPhones have them.
  static WidgetService? open() =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS
      ? const PhoneWidgetService()
      : null;

  @override
  Future<Taps> taps() async =>
      await _channel.invokeMapMethod<String, bool>('taps') ?? const {};

  @override
  Future<void> show(String picture, Taps handled) => _channel
      .invokeMethod<void>('show', {'picture': picture, 'handled': handled});
}

/// Replaced in main(). Null where there are no widgets.
final widgetServiceProvider = Provider<WidgetService?>((ref) => null);
