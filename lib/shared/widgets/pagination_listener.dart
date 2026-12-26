import 'package:flutter/material.dart';
import 'package:makanak/core/pagination/pagination_config.dart';

class PaginationListener extends StatefulWidget {
  const PaginationListener({
    super.key,
    required this.enabled,
    required this.onLoadMore,
    required this.builder,
    this.resetKey,
  });

  final bool enabled;
  final VoidCallback onLoadMore;
  final Widget Function(ScrollController) builder;
  final Object? resetKey;

  @override
  State<PaginationListener> createState() => _PaginationListenerState();
}

class _PaginationListenerState extends State<PaginationListener> {
  late final ScrollController _controller;
  bool _queued = false;
  bool _reset = false;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    _controller = ScrollController(onAttach: (_) => _scheduleCheck())
      ..addListener(_scheduleCheck);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = ModalRoute.isCurrentOf(context) ?? true;
    _scheduleCheck();
  }

  @override
  void didUpdateWidget(PaginationListener oldWidget) {
    super.didUpdateWidget(oldWidget);
    _reset |= widget.resetKey != oldWidget.resetKey;
    if (_reset || (widget.enabled && !oldWidget.enabled)) _scheduleCheck();
  }

  void _scheduleCheck() {
    if (_queued || !(_reset || widget.enabled)) return;
    _queued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _queued = false;
      if (!mounted || !_controller.hasClients) return;
      final position = _controller.position;
      if (!position.hasContentDimensions) return;
      if (_reset) {
        _reset = false;
        _controller.jumpTo(position.minScrollExtent);
      }
      if (_visible &&
          widget.enabled &&
          position.extentAfter <= PaginationConfig.scrollThreshold) {
        widget.onLoadMore();
      }
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  @override
  Widget build(BuildContext context) =>
      NotificationListener<ScrollMetricsNotification>(
        onNotification: (event) {
          if (event.depth == 0) _scheduleCheck();
          return false;
        },
        child: widget.builder(_controller),
      );

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }
}
