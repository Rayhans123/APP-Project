import 'dart:async';

import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

bool _reduced(BuildContext context) =>
    MediaQuery.maybeOf(context)?.disableAnimations ?? false;

/// Number that rolls from its old value to the new one.
class RollingNumber extends StatelessWidget {
  const RollingNumber({
    super.key,
    required this.value,
    required this.format,
    this.style,
    this.duration = const Duration(milliseconds: 650),
    this.maxLines,
    this.overflow,
  });

  final int value;
  final String Function(int) format;
  final TextStyle? style;
  final Duration duration;
  final int? maxLines;
  final TextOverflow? overflow;

  @override
  Widget build(BuildContext context) {
    if (_reduced(context)) {
      return Text(
        format(value),
        style: style,
        maxLines: maxLines,
        overflow: overflow,
      );
    }
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: value.toDouble()),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, animated, _) => Text(
        format(animated.round()),
        style: style,
        maxLines: maxLines,
        overflow: overflow,
      ),
    );
  }
}

/// Fades and slides its child in, delayed by [index] for a stagger effect.
class StaggeredItem extends StatefulWidget {
  const StaggeredItem({
    super.key,
    required this.index,
    required this.child,
    this.delayStep = const Duration(milliseconds: 70),
    this.duration = const Duration(milliseconds: 420),
  });

  final int index;
  final Widget child;
  final Duration delayStep;
  final Duration duration;

  @override
  State<StaggeredItem> createState() => _StaggeredItemState();
}

class _StaggeredItemState extends State<StaggeredItem>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: widget.duration,
  );
  Timer? _timer;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (_reduced(context)) {
      _controller.value = 1;
      return;
    }
    final delay = widget.delayStep * widget.index;
    _timer = Timer(delay, () {
      if (mounted) _controller.forward();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_reduced(context)) return widget.child;
    final curved = CurvedAnimation(
      parent: _controller,
      curve: Curves.easeOutCubic,
    );
    return FadeTransition(
      opacity: curved,
      child: SlideTransition(
        position: Tween<Offset>(
          begin: const Offset(0, 0.06),
          end: Offset.zero,
        ).animate(curved),
        child: widget.child,
      ),
    );
  }
}

/// Scale entrance driven by a spring simulation.
class SpringIn extends StatefulWidget {
  const SpringIn({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.beginScale = 0.88,
  });

  final Widget child;
  final Duration delay;
  final double beginScale;

  @override
  State<SpringIn> createState() => _SpringInState();
}

class _SpringInState extends State<SpringIn>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 650),
  );
  Timer? _timer;
  bool _started = false;
  bool _spring = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (_reduced(context)) {
      _controller.value = 1;
      return;
    }
    _spring = true;
    void run() {
      if (!mounted) return;
      _controller.animateWith(
        SpringSimulation(
          const SpringDescription(mass: 1, stiffness: 280, damping: 18),
          0,
          1,
          0,
        ),
      );
    }

    if (widget.delay == Duration.zero) {
      run();
    } else {
      _timer = Timer(widget.delay, run);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_reduced(context)) return widget.child;
    final curved = _spring
        ? CurvedAnimation(parent: _controller, curve: Curves.easeOut)
        : const AlwaysStoppedAnimation(1.0);
    return FadeTransition(
      opacity: curved,
      child: ScaleTransition(
        scale: Tween<double>(begin: widget.beginScale, end: 1).animate(curved),
        child: widget.child,
      ),
    );
  }
}

/// Scales down on press with a light spring back.
class PressableScale extends StatefulWidget {
  const PressableScale({super.key, required this.child});

  final Widget child;

  @override
  State<PressableScale> createState() => _PressableScaleState();
}

class _PressableScaleState extends State<PressableScale> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final reduced = _reduced(context);
    return Listener(
      onPointerDown: (_) => setState(() => _pressed = true),
      onPointerUp: (_) => setState(() => _pressed = false),
      onPointerCancel: (_) => setState(() => _pressed = false),
      child: AnimatedScale(
        scale: _pressed && !reduced ? 0.96 : 1,
        duration: reduced ? Duration.zero : const Duration(milliseconds: 180),
        curve: Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}
