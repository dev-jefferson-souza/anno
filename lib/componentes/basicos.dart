import 'package:flutter/material.dart';

import '../tema/tema.dart';
import 'movimento.dart';

/// Peças que flutuam: dock, folhas e botões do player.
List<BoxShadow> sombraAlta(Cores c) => [
      BoxShadow(color: c.sombra, blurRadius: 32, offset: const Offset(0, 14)),
    ];

List<BoxShadow> sombraDeCapa(Cores c) => [
      BoxShadow(
          color: c.sombra,
          blurRadius: 26,
          spreadRadius: -4,
          offset: const Offset(0, 14)),
    ];

/// Badge de categoria, filtro ou opção.
class Etiqueta extends StatelessWidget {
  const Etiqueta({
    super.key,
    required this.texto,
    required this.ativa,
    required this.onTap,
    this.onLongPress,
    this.discreta = false,
    this.larga = false,
  });

  final String texto;
  final bool ativa;
  final VoidCallback onTap;
  final VoidCallback? onLongPress;

  /// Sem o branco forte, para dentro do player.
  final bool discreta;
  final bool larga;

  @override
  Widget build(BuildContext context) {
    final c = Cores.de(context);
    final (fundo, letra) = discreta
        ? (
            ativa ? c.escolhaDiscreta : Colors.transparent,
            ativa ? c.texto : c.textoSuave
          )
        : (ativa ? c.texto : c.badge, ativa ? c.fundo : c.texto);
    return Apertavel(
      onTap: onTap,
      onLongPress: onLongPress,
      selecionado: ativa,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        height: discreta ? 40 : 44,
        width: larga ? double.infinity : null,
        padding:
            EdgeInsets.symmetric(horizontal: larga ? 6 : (discreta ? 15 : 18)),
        alignment: larga ? Alignment.center : null,
        decoration: BoxDecoration(
            color: fundo, borderRadius: BorderRadius.circular(24)),
        child: larga
            ? _texto(letra)
            : Center(widthFactor: 1, child: _texto(letra)),
      ),
    );
  }

  Widget _texto(Color letra) => Text(texto,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: Letras.botao.copyWith(color: letra, fontSize: discreta ? 14 : 15));
}

/// Uma escolha entre poucas, lado a lado.
class Escolha<T> extends StatelessWidget {
  const Escolha({
    super.key,
    required this.opcoes,
    required this.valor,
    required this.nome,
    required this.aoEscolher,
  });

  final List<T> opcoes;
  final T valor;
  final String Function(T) nome;
  final ValueChanged<T> aoEscolher;

  @override
  Widget build(BuildContext context) => Row(children: [
        for (final (i, o) in opcoes.indexed) ...[
          if (i > 0) const SizedBox(width: 6),
          Expanded(
            child: Etiqueta(
              texto: nome(o),
              ativa: o == valor,
              larga: true,
              onTap: () => aoEscolher(o),
            ),
          ),
        ],
      ]);
}

class BotaoRedondo extends StatelessWidget {
  const BotaoRedondo({
    super.key,
    required this.icone,
    required this.rotulo,
    required this.onTap,
    this.lado = 48,
    this.cor,
    this.fundo,
    this.tamanho = 23,
  });

  final IconData icone;
  final String rotulo;
  final VoidCallback? onTap;
  final double lado;
  final Color? cor;

  /// Transparente quando é só um ícone solto.
  final Color? fundo;
  final double tamanho;

  @override
  Widget build(BuildContext context) => Apertavel(
        onTap: onTap,
        rotulo: rotulo,
        child: Container(
          width: lado,
          height: lado,
          decoration: BoxDecoration(
              color: fundo ?? Cores.de(context).badge, shape: BoxShape.circle),
          child:
              Icon(icone, size: tamanho, color: cor ?? Cores.de(context).texto),
        ),
      );
}

class BotaoCheio extends StatelessWidget {
  const BotaoCheio({super.key, required this.texto, required this.onTap});

  final String texto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Apertavel(
        onTap: onTap,
        child: Container(
          height: 58,
          alignment: Alignment.center,
          decoration: BoxDecoration(
              color: Cores.de(context).acao,
              borderRadius: BorderRadius.circular(29)),
          child: Text(texto,
              style: Letras.botao.copyWith(color: Colors.white, fontSize: 16)),
        ),
      );
}

/// Aviso no lugar da lista: vazio, sem internet ou erro.
class Aviso extends StatelessWidget {
  const Aviso(this.texto, {super.key, this.acao, this.aoAgir});

  final String texto;
  final String? acao;
  final VoidCallback? aoAgir;

  @override
  Widget build(BuildContext context) => Aparece(
        child: Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: Medidas.margem, vertical: 24),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(texto,
                style: TextStyle(
                    fontSize: 16, color: Cores.de(context).textoSuave)),
            if (acao != null) ...[
              const SizedBox(height: 14),
              Etiqueta(texto: acao!, ativa: false, onTap: aoAgir!),
            ],
          ]),
        ),
      );
}

/// Transforma o erro técnico em algo que ajuda.
String erroAmigavel(String e) {
  if (e.contains('EmDescanso')) {
    return 'O YouTube pediu uma pausa nas buscas. Continuo sozinho em '
        'instantes.';
  }
  return e.contains('SocketException') ||
          e.contains('Failed host lookup') ||
          e.contains('ClientException')
      ? 'Sem conexão com a internet.'
      : 'O YouTube não respondeu como esperado.';
}

/// Painel que sobe de baixo, solto das bordas.
Future<T?> abrirFolha<T>(BuildContext context, String nome, Widget conteudo) =>
    showGeneralDialog<T>(
      context: context,
      barrierLabel: 'Fechar $nome',
      barrierDismissible: true,
      barrierColor: const Color(0x8C000000),
      transitionDuration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 420),
      transitionBuilder: (context, animacao, _, filho) => SlideTransition(
        position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(
            CurvedAnimation(
                parent: animacao,
                curve: Movimento.curva,
                reverseCurve: Curves.easeInCubic)),
        child: filho,
      ),
      pageBuilder: (context, _, __) {
        final c = Cores.de(context);
        final mq = MediaQuery.of(context);
        return Padding(
          padding: EdgeInsets.fromLTRB(10, mq.padding.top + 24, 10,
              12 + mq.padding.bottom + mq.viewInsets.bottom),
          child: Align(
            alignment: Alignment.bottomCenter,
            child: Semantics(
              scopesRoute: true,
              namesRoute: true,
              label: nome,
              explicitChildNodes: true,
              child: DecoratedBox(
                decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(Medidas.cantoFolha),
                    boxShadow: [BoxShadow(color: c.sombra, blurRadius: 32)]),
                child: Material(
                  color: c.elevada,
                  clipBehavior: Clip.antiAlias,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(Medidas.cantoFolha),
                      side: BorderSide(color: c.brilhoDaBorda)),
                  child: ConstrainedBox(
                    constraints:
                        const BoxConstraints(minWidth: 520, maxWidth: 520),
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(16, 22, 16, 16),
                      child: conteudo,
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );

/// Recado rápido no pé da tela.
void avisar(BuildContext context, String t,
    {String? acao, VoidCallback? aoAgir}) {
  final c = Cores.de(context);
  ScaffoldMessenger.of(context)
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      content: Text(t,
          textAlign: acao == null ? TextAlign.center : TextAlign.start,
          style: Letras.botao.copyWith(color: c.fundo)),
      action: acao == null
          ? null
          : SnackBarAction(
              label: acao, textColor: c.fundo, onPressed: aoAgir ?? () {}),
      persist: false,
      backgroundColor: c.texto,
      behavior: SnackBarBehavior.floating,
      duration: Duration(milliseconds: acao == null ? 1400 : 5000),
      margin: acao == null
          ? const EdgeInsets.fromLTRB(70, 0, 70, 20)
          // Fica mais tempo, então não cobre o dock.
          : const EdgeInsets.fromLTRB(24, 0, 24, 104),
      shape: const StadiumBorder(),
    ));
}
