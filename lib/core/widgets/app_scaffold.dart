import 'package:flutter/material.dart';

import '../theme/app_spacing.dart';

/// Standard scrollable/centered page container with responsive width and padding.
class AppScaffold extends StatefulWidget {
  const AppScaffold({
    super.key,
    required this.body,
    this.title,
    this.actions,
    this.floatingActionButton,
    this.maxContentWidth = AppBreakpoints.contentMaxWidth,
    this.scrollable = true,
    this.padding,
  });

  final Widget body;
  final String? title;
  final List<Widget>? actions;
  final Widget? floatingActionButton;
  final double? maxContentWidth;
  final bool scrollable;
  final EdgeInsetsGeometry? padding;

  @override
  State<AppScaffold> createState() => _AppScaffoldState();
}

class _AppScaffoldState extends State<AppScaffold> {
  final ScrollController _scrollController = ScrollController();

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final resolvedPadding = widget.padding ?? context.pagePadding;

    Widget content = Padding(
      padding: resolvedPadding,
      child: widget.body,
    );

    if (widget.maxContentWidth != null) {
      content = Center(
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: widget.maxContentWidth!),
          child: content,
        ),
      );
    }

    if (widget.scrollable) {
      content = Scrollbar(
        controller: _scrollController,
        child: SingleChildScrollView(
          controller: _scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          child: content,
        ),
      );
    }

    if (widget.title == null && widget.actions == null && widget.floatingActionButton == null) {
      return SafeArea(top: false, child: content);
    }

    return Scaffold(
      appBar: widget.title != null || widget.actions != null
          ? AppBar(
              title: widget.title != null ? Text(widget.title!) : null,
              actions: widget.actions,
            )
          : null,
      floatingActionButton: widget.floatingActionButton,
      body: SafeArea(child: content),
    );
  }
}
