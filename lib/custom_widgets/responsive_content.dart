import 'package:flutter/material.dart';

class ResponsiveContent extends StatelessWidget {
  const ResponsiveContent({
    super.key,
    required this.child,
    this.maxWidth = 680,
    this.padding = const EdgeInsets.fromLTRB(18, 14, 18, 24),
  });

  final Widget child;
  final double maxWidth;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final width = constraints.maxWidth > maxWidth
            ? maxWidth
            : constraints.maxWidth;

        return SingleChildScrollView(
          padding: padding,
          child: Center(
            child: SizedBox(width: width, child: child),
          ),
        );
      },
    );
  }
}
