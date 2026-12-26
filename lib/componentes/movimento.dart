import 'package:flutter/material.dart';

import '../tema/escala.dart';
import '../tema/tema.dart';

/// Entrada padrão: surge e sobe. Tudo que aparece na tela passa por aqui.
///
/// Com [memoria], cada [chave] anima só na primeira vez, para a rolagem
/// não repetir a animação.
class Aparece extends StatefulWidget {
  const Aparece({
    super.key,
    this.ordem = 0,
    this.memoria,
    this.chave,
    required this.child,
  });

  final int ordem;
  final Set<Object>? memoria;
  final Object? chave;
  final Widget child;

  @override
  State<Aparece> createState() => _ApareceState();
}

class _ApareceState extends State<Aparece> with SingleTickerProviderStateMixin {
  AnimationController? _c;
  late CurvedAnimation _curva;
  bool _pronto = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_pronto) return;
    _pronto = true;
    final chave = widget.chave;
    final nova =
        widget.memoria == null || chave == null || widget.memoria!.add(chave);
    if (!nova || MediaQuery.disableAnimationsOf(context)) return;
    final espera = Movimento.passo *
        widget.ordem.clamp(0, Movimento.passosMaximos).toInt();
    final total = espera + Movimento.entrada;
    final c = _c = AnimationController(vsync: this, duration: total);
    _curva = CurvedAnimation(
      parent: c,
      curve: Interval(espera.inMilliseconds / total.inMilliseconds, 1,
          curve: Movimento.curva),
    );
    c.forward();
  }

  @override
  void dispose() {
    if (_c != null) {
      _curva.dispose();
      _c!.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_c == null) return widget.child;
    return AnimatedBuilder(
      animation: _curva,
      child: widget.child,
      builder: (context, child) => Opacity(
        opacity: _curva.value.clamp(0, 1).toDouble(),
        child: Transform.translate(
          offset: Offset(0, Movimento.sobe * (1 - _curva.value)),
          child: child,
        ),
      ),
    );
  }
}

/// Saída padrão: quando [chave] muda, o antigo desce e some, e o novo entra.
class TrocaAnimada extends StatefulWidget {
  const TrocaAnimada({super.key, required this.chave, required this.child});

  final Object chave;
  final Widget child;

  @override
  State<TrocaAnimada> createState() => _TrocaAnimadaState();
}

class _TrocaAnimadaState extends State<TrocaAnimada>
    with SingleTickerProviderStateMixin {
  late final _c = AnimationController(vsync: this, duration: Movimento.saida);
  late Object _chave = widget.chave;
  late Widget _filho = widget.child;

  @override
  void didUpdateWidget(TrocaAnimada antigo) {
    super.didUpdateWidget(antigo);
    if (widget.chave == _chave) {
      _filho = widget.child;
      if (_c.value > 0) _c.reverse();
      return;
    }
    if (MediaQuery.disableAnimationsOf(context)) {
      _assumir();
    } else if (!_c.isAnimating || _c.status == AnimationStatus.reverse) {
      _sair();
    }
  }

  Future<void> _sair() async {
    try {
      await _c.forward().orCancel;
    } on TickerCanceled {
      return;
    }
    if (mounted) setState(_assumir);
  }

  void _assumir() {
    _chave = widget.chave;
    _filho = widget.child;
    _c.value = 0;
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _c,
        child: KeyedSubtree(key: ValueKey(_chave), child: _filho),
        builder: (context, child) => IgnorePointer(
          ignoring: _c.value > 0,
          child: Opacity(
            opacity: 1 - _c.value,
            child: Transform.translate(
              offset: Offset(0, Movimento.desce * _c.value),
              child: child,
            ),
          ),
        ),
      );
}

/// Base de tudo que se toca: encolhe e volta com mola.
///
/// A área de toque nunca fica menor que 44, mesmo no tamanho Mínimo.
class Apertavel extends StatefulWidget {
  const Apertavel({
    super.key,
    required this.onTap,
    this.onLongPress,
    this.rotulo,
    this.selecionado,
    this.garantirToque = true,
    required this.child,
  });

  final VoidCallback? onTap;
  final VoidCallback? onLongPress;
  final String? rotulo;
  final bool? selecionado;
  final bool garantirToque;
  final Widget child;

  @override
  State<Apertavel> createState() => _ApertavelState();
}

class _ApertavelState extends State<Apertavel> {
  bool _apertado = false;

  void _mudar(bool v) {
    if (_apertado != v) setState(() => _apertado = v);
  }

  @override
  Widget build(BuildContext context) {
    Widget filho = AnimatedScale(
      scale: _apertado ? .95 : 1,
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 280),
      curve: _apertado ? Curves.easeOut : Movimento.mola,
      child: widget.child,
    );
    if (widget.garantirToque) {
      final minimo = Medidas.toque / Escala.de(context);
      filho = ConstrainedBox(
        constraints: BoxConstraints(minWidth: minimo, minHeight: minimo),
        child: Center(widthFactor: 1, heightFactor: 1, child: filho),
      );
    }
    return Semantics(
      container: true,
      button: true,
      enabled: widget.onTap != null,
      selected: widget.selecionado,
      label: widget.rotulo,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        onLongPress: widget.onLongPress,
        onTapDown: widget.onTap == null ? null : (_) => _mudar(true),
        onTapUp: (_) => _mudar(false),
        onTapCancel: () => _mudar(false),
        child: filho,
      ),
    );
  }
}
