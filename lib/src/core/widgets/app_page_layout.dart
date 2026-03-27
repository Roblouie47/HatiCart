import 'package:flutter/material.dart';

class AppPageLayout extends StatelessWidget {
  const AppPageLayout({
    super.key,
    required this.children,
    this.header,
    this.padding = const EdgeInsets.fromLTRB(20, 20, 20, 120),
    this.topSafeArea = true,
    this.bottomSafeArea = false,
    this.controller,
  });

  final Widget? header;
  final List<Widget> children;
  final EdgeInsetsGeometry padding;
  final bool topSafeArea;
  final bool bottomSafeArea;
  final ScrollController? controller;

  @override
  Widget build(BuildContext context) {
    final resolvedPadding = padding.resolve(Directionality.of(context));
    final viewInsets = MediaQuery.viewInsetsOf(context);

    return SafeArea(
      top: topSafeArea,
      bottom: bottomSafeArea,
      child: ListView(
        controller: controller,
        padding: resolvedPadding.copyWith(
          bottom: resolvedPadding.bottom + viewInsets.bottom,
        ),
        keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        children: [
          Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (header != null) ...[header!, const SizedBox(height: 20)],
                  ...children,
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
