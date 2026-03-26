import 'package:flutter/material.dart';

class ResponsiveWrapGrid extends StatelessWidget {
  const ResponsiveWrapGrid({
    super.key,
    required this.children,
    this.maxColumns = 4,
    this.spacing = 14,
    this.runSpacing = 14,
  });

  final List<Widget> children;
  final int maxColumns;
  final double spacing;
  final double runSpacing;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) {
      return const SizedBox.shrink();
    }

    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = _columnsForWidth(constraints.maxWidth);
        final availableWidth = constraints.maxWidth - (spacing * (columns - 1));
        final tileWidth = columns <= 1
            ? constraints.maxWidth
            : availableWidth / columns;

        return Wrap(
          spacing: spacing,
          runSpacing: runSpacing,
          children: [
            for (final child in children)
              SizedBox(width: tileWidth, child: child),
          ],
        );
      },
    );
  }

  int _columnsForWidth(double width) {
    if (width >= 1080) {
      return maxColumns;
    }
    if (width >= 760) {
      return maxColumns.clamp(1, 3);
    }
    if (width >= 520) {
      return maxColumns.clamp(1, 2);
    }
    return 1;
  }
}
