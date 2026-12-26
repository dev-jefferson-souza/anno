import 'dart:async';

import 'package:flutter/widgets.dart';

/// Animação contínua a 30 quadros por segundo.
///
/// Um [AnimationController] desenha na frequência da tela, até 120 vezes por
/// segundo, enquanto durar. Em movimento lento ou pequeno a diferença não
/// aparece, e a placa de vídeo descansa entre um quadro e outro.
class Ritmo extends StatefulWidget {
  const Ritmo({
    super.key,
    required this.volta,
    required this.ligado,
    required this.builder,
    this.child,
  });

  /// Tempo de ir de 0 a 1.
  final Duration volta;
  final bool ligado;
  final Widget Function(BuildContext context, double valor, Widget? child)
      builder;
  final Widget? child;

  @override
  State<Ritmo> createState() => _RitmoState();
}

class _RitmoState extends State<Ritmo> {
  static const _quadro = Duration(microseconds: 33333);

  final _valor = ValueNotifier<double>(0);
  late final AppLifecycleListener _ciclo;
  Timer? _timer;
  bool _visivel = true;
  bool _naFrente = true;

  @override
  void initState() {
    super.initState();
    _ciclo = AppLifecycleListener(
      onHide: () => _app(naFrente: false),
      onShow: () => _app(naFrente: true),
    );
  }

  void _app({required bool naFrente}) {
    _naFrente = naFrente;
    _ajustar();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // Falso quando outra tela cobre esta.
    _visivel = TickerMode.of(context);
    _ajustar();
  }

  @override
  void didUpdateWidget(Ritmo antigo) {
    super.didUpdateWidget(antigo);
    _ajustar();
  }

  void _ajustar() {
    final anda = widget.ligado &&
        _visivel &&
        _naFrente &&
        !MediaQuery.disableAnimationsOf(context);
    if (!anda) {
      _timer?.cancel();
      _timer = null;
      return;
    }
    _timer ??= Timer.periodic(_quadro, (_) {
      _valor.value = (_valor.value +
              _quadro.inMicroseconds / widget.volta.inMicroseconds) %
          1;
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _ciclo.dispose();
    _valor.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: _valor,
        builder: widget.builder,
        child: widget.child,
      );
}
