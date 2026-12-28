import 'dart:async';

import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:material_ui/material_ui.dart';

/// 只让溢出的播放信息滚动，短标题不启动计时器。
class ScrollingTitle extends StatelessWidget {
  const ScrollingTitle(
    this.text, {
    super.key,
    required this.style,
    this.textAlign,
  });

  final String text;
  final TextStyle style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) {
    final effectiveStyle = DefaultTextStyle.of(context).style.merge(style);
    final scaler = MediaQuery.textScalerOf(context);
    double width(String value) => TextPainter.computeWidth(
      text: TextSpan(text: value, style: effectiveStyle),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      locale: Localizations.maybeLocaleOf(context),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (width(text) <= constraints.maxWidth) {
          return Text(text, style: style, textAlign: textAlign, maxLines: 1);
        }
        final loop = text + '\u00a0' * 10;
        return RepaintBoundary(
          child: ClipRect(
            child: OverflowBox(
              alignment: Alignment.centerLeft,
              fit: OverflowBoxFit.deferToChild,
              maxWidth: double.infinity,
              child: _MovingTitle(
                key: ValueKey(text),
                distance: width(loop),
                child: RepaintBoundary(
                  child: Text(
                    loop + text,
                    style: style,
                    textDirection: TextDirection.ltr,
                    semanticsLabel: text,
                    maxLines: 1,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _MovingTitle extends StatefulWidget {
  const _MovingTitle({super.key, required this.distance, required this.child});

  final double distance;
  final Widget child;

  @override
  State<_MovingTitle> createState() => _MovingTitleState();
}

class _MovingTitleState extends State<_MovingTitle>
    with WidgetsBindingObserver {
  Timer? _timer;
  double _offset = 0;
  bool _visible = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _visible = TickerMode.valuesOf(context).enabled;
    _updateTimer();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) => _updateTimer();

  void _updateTimer() {
    final state = WidgetsBinding.instance.lifecycleState;
    if (!_visible ||
        state == AppLifecycleState.hidden ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.detached) {
      _timer?.cancel();
      _timer = null;
      return;
    }
    if (_timer != null) return;

    // 按屏幕刷新率取整分频，保持每秒 40 个逻辑像素，不驱动整页高刷。
    final interval = Duration(
      milliseconds: View.of(context).display.refreshRate >= 115 ? 25 : 33,
    );
    final start = _offset;
    _timer = Timer.periodic(interval, (timer) {
      final offset = start + timer.tick * interval.inMilliseconds * 40 / 1000;
      if (offset >= widget.distance) {
        timer.cancel();
        _timer = Timer(const Duration(seconds: 2), () {
          _timer = null;
          _updateTimer();
        });
        setState(() => _offset = 0);
      } else {
        setState(() => _offset = offset);
      }
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      Transform.translate(offset: Offset(-_offset, 0), child: widget.child);
}
