import '../../core/day.dart';

class Habit {
  const Habit({
    required this.id,
    required this.name,
    required this.icon,
    required this.created,
    this.partner,
  });

  final String id;
  final String name;

  /// A key of `habitIcons`.
  final String icon;
  final Day created;

  /// The friend this habit is shared with, or null for a habit of my own.
  final String? partner;

  Habit copyWith({String? name, String? icon}) => Habit(
    id: id,
    name: name ?? this.name,
    icon: icon ?? this.icon,
    created: created,
  );

  Map<String, Object> toJson() => {
    'id': id,
    'name': name,
    'icon': icon,
    'created': created.key,
  };
}
