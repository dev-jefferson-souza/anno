import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../player/reprodutor.dart';
import '../tema/tema.dart';

/// Toque duplo sobre o vídeo: na direita adianta, na esquerda volta.
///
/// Depois do primeiro, cada toque seguido soma mais um passo.
class ToqueDuplo extends StatefulWidget {
  const ToqueDuplo(this.r, {super.key, this.aoTocar, this.rotulo});

  final Reprodutor r;

  /// Toque simples.
  final VoidCallback? aoTocar;

  /// O que o toque simples faz, para o leitor de tela.
  final String? rotulo;

  @override
  State<ToqueDuplo> createState() => _ToqueDuploState();
}

class _ToqueDuploState extends State<ToqueDuplo> {
  static const _passo = Duration(seconds: 10);
  static const _espera = Duration(milliseconds: 750);

  Timer? _fim;
  Offset _onde = Offset.zero;
  bool _pulando = false;
  bool _frente = true;
  int _passos = 0;

  /// O player avisa a posição uma vez por segundo. Numa sequência rápida, a
  /// conta parte de onde o último pulo deveria ter chegado.
  Duration _alvo = Duration.zero;

  @override
  void dispose() {
    _fim?.cancel();
    super.dispose();
  }

  void _pular(Offset onde) {
    final total = widget.r.duracao.value;
    if (total <= Duration.zero) return;
    final frente = onde.dx > context.size!.width / 2;
    final base = _pulando ? _alvo : widget.r.posicao.value;
    var alvo = frente ? base + _passo : base - _passo;
    // Um pouco antes do fim, para adiantar não trocar de vídeo sem querer.
    final ultimo = total - const Duration(seconds: 1);
    if (alvo > ultimo) alvo = base > ultimo ? base : ultimo;
    if (alvo < Duration.zero) alvo = Duration.zero;
    setState(() {
      _passos = _pulando && frente == _frente ? _passos + 1 : 1;
      _frente = frente;
      _pulando = true;
      _alvo = alvo;
    });
    unawaited(HapticFeedback.selectionClick());
    unawaited(widget.r.seek(alvo));
    _fim?.cancel();
    _fim = Timer(_espera, () => setState(() => _pulando = false));
  }

  @override
  Widget build(BuildContext context) => Semantics(
        button: widget.aoTocar != null,
        label: widget.rotulo,
        onTap: widget.aoTocar,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          // Quem usa leitor de tela avança pela barra de progresso.
          excludeFromSemantics: true,
          onTapUp: _pulando ? (d) => _pular(d.localPosition) : null,
          onTap: _pulando ? null : widget.aoTocar,
          onDoubleTapDown: _pulando ? null : (d) => _onde = d.localPosition,
          onDoubleTap: _pulando ? null : () => _pular(_onde),
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: Row(children: [
                for (final frente in const [false, true])
                  Expanded(
                    child: Center(
                      child: _Aviso(
                        visivel: _pulando && frente == _frente,
                        frente: frente,
                        segundos: _passos * _passo.inSeconds,
                      ),
                    ),
                  ),
              ]),
            ),
          ),
        ),
      );
}

class _Aviso extends StatelessWidget {
  const _Aviso(
      {required this.visivel, required this.frente, required this.segundos});

  final bool visivel;
  final bool frente;
  final int segundos;

  @override
  Widget build(BuildContext context) {
    final tempo = MediaQuery.disableAnimationsOf(context)
        ? Duration.zero
        : visivel
            ? const Duration(milliseconds: 240)
            : Movimento.saida;
    return AnimatedSlide(
      offset: visivel ? Offset.zero : const Offset(0, .2),
      duration: tempo,
      curve: Movimento.curva,
      child: AnimatedOpacity(
        opacity: visivel ? 1 : 0,
        duration: tempo,
        child: Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
              color: const Color(0x99000000),
              borderRadius: BorderRadius.circular(22)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(
                frente
                    ? Icons.fast_forward_rounded
                    : Icons.fast_rewind_rounded,
                size: 22,
                color: Colors.white),
            const SizedBox(width: 8),
            Text('$segundos s',
                style: Letras.botao.copyWith(color: Colors.white)),
          ]),
        ),
      ),
    );
  }
}
