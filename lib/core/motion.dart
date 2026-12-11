import 'package:flutter/material.dart';

import 'design.dart';

/// Small, reusable motion helpers.
///
/// The rule everywhere: fast enough to never feel like waiting (120-260 ms),
/// springy enough to feel alive, and physically plausible — things squash when
/// pressed and settle when released. Motion is skipped entirely when the OS
/// asks for it (`MediaQuery.disableAnimations`, the "remove animations"
/// accessibility switch), so the app stays usable for people who need it still.

/// How long a card takes to ease in when a page opens.
const kEnter = Duration(milliseconds: 260);

/// Staggers children of a list: each one starts a little after the previous.
Duration enterDelay(int index, {int stepMs = 45, int max = 8}) =>
    Duration(milliseconds: stepMs * (index < max ? index : max));

/// Fades + lifts its child in on first build. Wrap list rows with it and add
/// [enterDelay] to get a gentle cascade instead of everything popping at once.
class NReveal extends StatefulWidget {
  const NReveal({
    super.key,
    required this.child,
    this.delay = Duration.zero,
    this.offset = 14,
    this.enabled = true,
  });

  final Widget child;
  final Duration delay;

  /// How far (logically down) the child starts from its final position.
  final double offset;
  final bool enabled;

  @override
  State<NReveal> createState() => _NRevealState();
}

class _NRevealState extends State<NReveal> {
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    if (!widget.enabled) {
      _shown = true;
      return;
    }
    // One frame later, so the first paint has the "before" state.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (widget.delay > Duration.zero) {
        await Future<void>.delayed(widget.delay);
      }
      if (mounted) setState(() => _shown = true);
    });
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce || !widget.enabled) return widget.child;
    final curved = CurvedAnimation(
      parent: _Always(_shown ? 1 : 0),
      curve: Curves.easeOutCubic,
    );
    return AnimatedBuilder(
      animation: curved,
      builder: (_, child) => Opacity(
        opacity: curved.value,
        child: Transform.translate(
          offset: Offset(0, (1 - curved.value) * widget.offset),
          child: child,
        ),
      ),
      child: widget.child,
    );
  }
}

/// A 0/1 "animation" driven by a bool, so [AnimatedBuilder] can interpolate a
/// single step without an AnimationController per row.
class _Always extends Animation<double> {
  _Always(this.value);
  @override
  final double value;
  @override
  void addListener(VoidCallback listener) {}
  @override
  void removeListener(VoidCallback listener) {}
  @override
  void addStatusListener(AnimationStatusListener listener) {}
  @override
  void removeStatusListener(AnimationStatusListener listener) {}
  @override
  AnimationStatus get status => AnimationStatus.completed;
}

/// Squashes on press: scales to [pressedScale] and back with a springy curve.
/// Used by every tappable card and button so the whole app answers the finger.
class PressScale extends StatefulWidget {
  const PressScale({
    super.key,
    required this.child,
    this.onTap,
    this.onLongPress,
    this.pressedScale = 0.97,
  });

  final Widget child;
  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final double pressedScale;

  @override
  State<PressScale> createState() => _PressScaleState();
}

class _PressScaleState extends State<PressScale> {
  bool _down = false;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final scale = _down && !reduce ? widget.pressedScale : 1.0;
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: widget.onTap,
      onLongPress: widget.onLongPress,
      onTapDown: (_) => setState(() => _down = true),
      onTapUp: (_) => setState(() => _down = false),
      onTapCancel: () => setState(() => _down = false),
      child: AnimatedScale(
        scale: scale,
        duration: Duration(milliseconds: _down ? 90 : 220),
        curve: _down ? Curves.easeOut : Curves.easeOutBack,
        child: widget.child,
      ),
    );
  }
}

/// A number that counts up to its value when it appears (and animates on every
/// change). Reading a total that slides into place feels alive; a number that
/// is simply printed does not.
class AnimatedNumber extends StatelessWidget {
  const AnimatedNumber(
    this.value, {
    super.key,
    required this.builder,
    this.duration = const Duration(milliseconds: 520),
  });

  final int value;
  final Widget Function(BuildContext context, int value) builder;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce) return builder(context, value);
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value.toDouble()),
      duration: duration,
      curve: Curves.easeOutCubic,
      builder: (context, v, _) => builder(context, v.round()),
    );
  }
}

/// A calm "breathing" halo behind a running timer. Starts and stops with the
/// [active] flag; costs one small repaint, no layout.
class PulseGlow extends StatefulWidget {
  const PulseGlow({
    super.key,
    required this.child,
    required this.active,
    this.color,
  });

  final Widget child;
  final bool active;
  final Color? color;

  @override
  State<PulseGlow> createState() => _PulseGlowState();
}

class _PulseGlowState extends State<PulseGlow>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1800),
  );

  @override
  void initState() {
    super.initState();
    if (widget.active) _c.repeat(reverse: true);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Honour "reduce motion" and give tests a fixed point.
    if (MediaQuery.maybeDisableAnimationsOf(context) ?? false) {
      _c.stop();
    } else if (widget.active && !_c.isAnimating) {
      _c.repeat(reverse: true);
    }
  }

  @override
  void didUpdateWidget(covariant PulseGlow old) {
    super.didUpdateWidget(old);
    if (widget.active && !_c.isAnimating) {
      _c.repeat(reverse: true);
    } else if (!widget.active && _c.isAnimating) {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reduce || !widget.active) return widget.child;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final t = Curves.easeInOut.transform(_c.value);
        return DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            boxShadow: [
              BoxShadow(
                color:
                    (widget.color ?? N.glow).withValues(alpha: 0.10 + 0.16 * t),
                blurRadius: 20 + 26 * t,
                spreadRadius: 2 + 6 * t,
              ),
            ],
          ),
          child: child,
        );
      },
      child: widget.child,
    );
  }
}
