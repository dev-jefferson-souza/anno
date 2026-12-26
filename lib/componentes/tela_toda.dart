import 'package:flutter/material.dart';

import '../tema/tema.dart';
import 'basicos.dart';

/// Abre na tela toda, subindo, algo que o player mostra pela metade.
Future<void> abrirTelaToda(
  BuildContext context, {
  required String titulo,
  required String fechar,
  required Widget detalhe,
  required Widget corpo,
}) {
  final parado = MediaQuery.disableAnimationsOf(context);
  return Navigator.of(context).push(PageRouteBuilder<void>(
    settings: RouteSettings(name: titulo),
    transitionDuration:
        parado ? Duration.zero : const Duration(milliseconds: 420),
    reverseTransitionDuration:
        parado ? Duration.zero : const Duration(milliseconds: 240),
    pageBuilder: (_, __, ___) => _TelaToda(titulo, fechar, detalhe, corpo),
    transitionsBuilder: (_, a, __, filho) => SlideTransition(
      position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(
          CurvedAnimation(
              parent: a,
              curve: Movimento.curva,
              reverseCurve: Curves.easeInCubic)),
      child: filho,
    ),
  ));
}

class _TelaToda extends StatelessWidget {
  const _TelaToda(this.titulo, this.fechar, this.detalhe, this.corpo);

  final String titulo;
  final String fechar;
  final Widget detalhe;
  final Widget corpo;

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          bottom: false,
          child: Column(children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 10, 16, 10),
              child: Row(children: [
                Expanded(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(titulo, style: Letras.folha),
                        const SizedBox(height: 2),
                        DefaultTextStyle.merge(
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Letras.detalhe
                              .copyWith(color: Cores.de(context).textoSuave),
                          child: detalhe,
                        ),
                      ]),
                ),
                const SizedBox(width: 12),
                BotaoRedondo(
                    icone: Icons.close_fullscreen_rounded,
                    rotulo: fechar,
                    tamanho: 21,
                    onTap: () => Navigator.pop(context)),
              ]),
            ),
            Expanded(child: corpo),
          ]),
        ),
      );
}
