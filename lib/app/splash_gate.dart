import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import 'providers.dart';

class SplashGate extends ConsumerStatefulWidget {
  const SplashGate({super.key, required this.child});

  static const background = Color(0xFF120A1C);
  static const image = AssetImage('assets/images/splash.jpg');
  static const minVisible = Duration(milliseconds: 1500);
  static const maxLoading = Duration(seconds: 5);
  static const fade = Duration(milliseconds: 450);

  final Widget child;

  @override
  ConsumerState<SplashGate> createState() => _SplashGateState();
}

class _SplashGateState extends ConsumerState<SplashGate> {
  bool _started = false;
  bool _fading = false;
  bool _done = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _run();
  }

  Future<void> _run() async {
    final binding = WidgetsBinding.instance..deferFirstFrame();
    try {
      await precacheImage(SplashGate.image, context, onError: (_, _) {});
    } finally {
      binding.allowFirstFrame();
    }
    if (!mounted) return;
    await Future.wait([Future<void>.delayed(SplashGate.minVisible), _loadData()]);
    if (mounted) setState(() => _fading = true);
  }

  Future<void> _loadData() async {
    try {
      await Future.wait([
        ref.read(profileProvider.future),
        ref.read(booksProvider.future),
      ]).timeout(SplashGate.maxLoading);
    } on Object {
      // 
    }
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      textDirection: TextDirection.ltr,
      fit: StackFit.expand,
      children: [
        widget.child,
        if (!_done)
          IgnorePointer(
            ignoring: _fading,
            child: AnimatedOpacity(
              opacity: _fading ? 0 : 1,
              duration: SplashGate.fade,
              curve: Curves.easeOut,
              onEnd: () => setState(() => _done = true),
              child: const AnnotatedRegion<SystemUiOverlayStyle>(
                value: SystemUiOverlayStyle.light,
                child: ColoredBox(
                  color: SplashGate.background,
                  child: Image(
                    image: SplashGate.image,
                    fit: BoxFit.cover,
                    alignment: Alignment(0, 0.3),
                    excludeFromSemantics: true,
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}
