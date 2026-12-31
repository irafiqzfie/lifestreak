import 'package:material_ui/material_ui.dart';

import '../../core/theme.dart';

/// A round initial. Mine is green, friends each keep a colour of their own.
class Avatar extends StatelessWidget {
  const Avatar(this.name, {super.key, this.id, this.size = 48});
  final String name;

  /// The friend's account, or null for me.
  final String? id;
  final double size;

  static const _mine = Color(0xFFA9EFC1);
  static const _friends = [
    Color(0xFFFFD08A), Color(0xFFB5DEFA), Color(0xFFF6CBE6), //
    Color(0xFFDCD2FA), Color(0xFFFFC2B0),
  ];

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Container(
      width: size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: id == null
            ? _mine
            : _friends[id!.codeUnits.fold(0, (a, b) => a + b) %
                  _friends.length],
      ),
      child: Text(
        name.isEmpty ? '' : name.characters.first.toUpperCase(),
        textScaler: TextScaler.noScaling,
        style: display(size * .38, height: 1, color: Palette.ink),
      ),
    ),
  );
}

/// Me and a friend, side by side with a small overlap.
class Duo extends StatelessWidget {
  const Duo({
    super.key,
    required this.me,
    required this.friend,
    required this.friendId,
    required this.size,
    required this.edge,
  });
  final String me, friend, friendId;
  final double size;

  /// The colour behind, which parts the two circles.
  final Color edge;

  @override
  Widget build(BuildContext context) => SizedBox(
    width: size * 1.8 + 8,
    height: size + 8,
    child: Stack(
      children: [
        Positioned(left: 0, top: 4, child: Avatar(me, size: size)),
        Positioned(
          right: 0,
          top: 0,
          child: Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: edge, shape: BoxShape.circle),
            child: Avatar(friend, id: friendId, size: size),
          ),
        ),
      ],
    ),
  );
}
