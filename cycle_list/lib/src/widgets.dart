import 'package:flutter/material.dart';

import 'theme.dart';

/// Shows where the active item sits in the loop (DESIGN-05): one segment per
/// item with the active one in the list's colour. Long lists collapse into a
/// single track with a marker.
class LoopTrack extends StatelessWidget {
  const LoopTrack({
    super.key,
    required this.count,
    required this.index,
    required this.color,
  });

  static const maxSegments = 24;

  final int count;
  final int index;
  final Color color;

  @override
  Widget build(BuildContext context) {
    final f = Flavor.of(context);
    final duration = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : const Duration(milliseconds: 220);
    if (count <= maxSegments) {
      return Row(
        children: [
          for (var i = 0; i < count; i++) ...[
            if (i > 0) const SizedBox(width: 4),
            Expanded(
              child: AnimatedContainer(
                duration: duration,
                curve: Curves.easeOut,
                height: 6,
                decoration: BoxDecoration(
                  color: i == index ? color : f.surface0,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ],
        ],
      );
    }
    return LayoutBuilder(builder: (context, box) {
      const marker = 18.0;
      final x = (box.maxWidth - marker) * index / (count - 1);
      return SizedBox(
        height: 6,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned.fill(
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: f.surface0,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
            AnimatedPositioned(
              duration: duration,
              curve: Curves.easeOut,
              left: x,
              width: marker,
              top: 0,
              bottom: 0,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: color,
                  borderRadius: BorderRadius.circular(3),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }
}

/// A small filled circle in a list's colour.
class ListDot extends StatelessWidget {
  const ListDot({super.key, required this.color, this.size = 12});
  final Color color;
  final double size;

  @override
  Widget build(BuildContext context) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(color: color, shape: BoxShape.circle),
      );
}
