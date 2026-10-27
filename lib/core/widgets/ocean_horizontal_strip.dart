import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

/// Mantiene el gesto táctil y ofrece controles explícitos para mouse.
class OceanHorizontalStrip extends StatefulWidget {
  const OceanHorizontalStrip({required this.child, super.key});

  final Widget child;

  @override
  State<OceanHorizontalStrip> createState() => _OceanHorizontalStripState();
}

class _OceanHorizontalStripState extends State<OceanHorizontalStrip> {
  final _controller = ScrollController();
  bool _before = false;
  bool _after = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_sync);
  }

  void _sync() {
    if (!mounted || !_controller.hasClients) {
      return;
    }
    final position = _controller.position;
    if (!position.hasContentDimensions) {
      return;
    }
    final before = position.extentBefore > 1;
    final after = position.extentAfter > 1;
    if (_before != before || _after != after) {
      setState(() {
        _before = before;
        _after = after;
      });
    }
  }

  void _move(int direction) {
    if (!_controller.hasClients) {
      return;
    }
    final position = _controller.position;
    final target =
        (_controller.offset + direction * position.viewportDimension * .8)
            .clamp(position.minScrollExtent, position.maxScrollExtent)
            .toDouble();
    if (MediaQuery.of(context).disableAnimations) {
      _controller.jumpTo(target);
    } else {
      _controller.animateTo(
        target,
        duration: const Duration(milliseconds: 240),
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_sync);
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final platform = Theme.of(context).platform;
    final desktop =
        platform == TargetPlatform.windows ||
        platform == TargetPlatform.macOS ||
        platform == TargetPlatform.linux;
    final controls = desktop || MediaQuery.sizeOf(context).width >= 700;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (controls)
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              IconButton.outlined(
                tooltip: 'Ver anteriores',
                onPressed: _before ? () => _move(-1) : null,
                icon: const Icon(Icons.chevron_left),
              ),
              const SizedBox(width: 8),
              IconButton.outlined(
                tooltip: 'Ver siguientes',
                onPressed: _after ? () => _move(1) : null,
                icon: const Icon(Icons.chevron_right),
              ),
            ],
          ),
        NotificationListener<ScrollMetricsNotification>(
          onNotification: (_) {
            WidgetsBinding.instance.addPostFrameCallback((_) => _sync());
            return false;
          },
          child: ScrollConfiguration(
            behavior: ScrollConfiguration.of(context).copyWith(
              scrollbars: false,
              dragDevices: {
                ...ScrollConfiguration.of(context).dragDevices,
                PointerDeviceKind.mouse,
              },
            ),
            child: Scrollbar(
              controller: _controller,
              thumbVisibility: controls,
              notificationPredicate: (notification) => notification.depth == 0,
              child: SingleChildScrollView(
                controller: _controller,
                primary: false,
                scrollDirection: Axis.horizontal,
                padding: EdgeInsets.only(bottom: controls ? 14 : 0),
                child: widget.child,
              ),
            ),
          ),
        ),
      ],
    );
  }
}
