import 'dart:async';

import 'package:flutter/material.dart';

import '../componentes/basicos.dart';
import '../componentes/lista.dart';
import '../componentes/movimento.dart';
import '../componentes/video.dart';
import '../dados/catalogo.dart';
import '../dados/fonte_de_videos.dart';
import '../estado/listas.dart';
import '../tema/tema.dart';

/// Os comentários na tela toda. O som continua.
Future<void> abrirComentarios(
    BuildContext context, ItemVideo v, ListaPaginada<Comentario> lista) {
  final parado = MediaQuery.disableAnimationsOf(context);
  return Navigator.of(context).push(PageRouteBuilder<void>(
    settings: const RouteSettings(name: 'comentarios'),
    transitionDuration:
        parado ? Duration.zero : const Duration(milliseconds: 420),
    reverseTransitionDuration:
        parado ? Duration.zero : const Duration(milliseconds: 240),
    pageBuilder: (_, __, ___) => _TelaDosComentarios(v, lista),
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

class _TelaDosComentarios extends StatelessWidget {
  const _TelaDosComentarios(this.v, this.lista);

  final ItemVideo v;
  final ListaPaginada<Comentario> lista;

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
                        const Text('Comentários', style: Letras.folha),
                        const SizedBox(height: 2),
                        Text(v.titulo,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Letras.detalhe
                                .copyWith(color: Cores.de(context).textoSuave)),
                      ]),
                ),
                const SizedBox(width: 12),
                BotaoRedondo(
                    icone: Icons.close_fullscreen_rounded,
                    rotulo: 'Fechar comentários',
                    tamanho: 21,
                    onTap: () => Navigator.pop(context)),
              ]),
            ),
            Expanded(
                child: ListaDeComentarios(v, lista,
                    embaixo: 30 + MediaQuery.paddingOf(context).bottom)),
          ]),
        ),
      );
}

/// Usada na metade do player e na tela cheia, com a mesma lista.
class ListaDeComentarios extends StatelessWidget {
  const ListaDeComentarios(this.v, this.lista, {super.key, this.embaixo = 30});

  final ItemVideo v;
  final ListaPaginada<Comentario> lista;
  final double embaixo;

  @override
  Widget build(BuildContext context) {
    final c = Cores.de(context);
    lista.garantir();
    return ListenableBuilder(
      listenable: lista,
      builder: (context, _) {
        final itens = lista.itens;
        final incertos = itens.any((x) => x.incerto);
        return ListView.builder(
          padding: EdgeInsets.only(top: 4, bottom: embaixo),
          itemCount: itens.length + 2,
          itemBuilder: (context, i) {
            if (i == 0) {
              return incertos
                  ? Padding(
                      padding: const EdgeInsets.fromLTRB(24, 2, 24, 6),
                      child: Text(
                          'O YouTube só informa o ano aproximado. Alguns podem '
                          'ser do ano seguinte.',
                          style: Letras.detalhe.copyWith(color: c.textoSuave)),
                    )
                  : const SizedBox.shrink();
            }
            if (i > itens.length) return _pe();
            final x = itens[i - 1];
            final chave = '${x.autor}${x.texto}';
            return Aparece(
              key: ValueKey(chave),
              memoria: lista.memoria,
              chave: chave,
              ordem: (i - 1) % 20,
              child: _Comentario(x),
            );
          },
        );
      },
    );
  }

  Widget _pe() =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        if (lista.carregando) const _Esperando(),
        if (lista.erro != null)
          Aviso(erroAmigavel(lista.erro!),
              acao: 'Tentar de novo', aoAgir: lista.continuar),
        if (lista.vazia && !lista.temMais)
          const Aviso('Não achei comentários desse período.'),
        if (!lista.carregando && lista.comecou)
          Padding(
            padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
            child: Wrap(spacing: 8, runSpacing: 8, children: [
              if (lista.temMais || lista.cansou)
                Etiqueta(
                    texto: 'Carregar mais',
                    ativa: false,
                    onTap: () => unawaited(lista.continuar())),
              Etiqueta(
                  texto: 'Comentar no YouTube',
                  ativa: false,
                  onTap: () => abrirNoYoutube(v.id)),
            ]),
          ),
      ]);
}

class _Esperando extends StatelessWidget {
  const _Esperando();

  @override
  Widget build(BuildContext context) => const Padding(
        padding: EdgeInsets.all(20),
        child: Center(
          child: SizedBox.square(
              dimension: 26, child: CircularProgressIndicator(strokeWidth: 3)),
        ),
      );
}

/// Um comentário, com curtidas e as respostas que abrem no lugar.
class _Comentario extends StatefulWidget {
  const _Comentario(this.x);

  final Comentario x;

  @override
  State<_Comentario> createState() => _ComentarioState();
}

class _ComentarioState extends State<_Comentario>
    with AutomaticKeepAliveClientMixin {
  ListaPaginada<Comentario>? _respostas;
  bool _aberto = false;

  /// Rolar para longe não fecha as respostas.
  @override
  bool get wantKeepAlive => _respostas != null;

  @override
  void dispose() {
    _respostas?.dispose();
    super.dispose();
  }

  void _alternar() {
    final buscar = widget.x.respostas;
    if (buscar == null) return;
    setState(() => _aberto = !_aberto);
    (_respostas ??=
            ListaPaginada(buscar, (c) => '${c.autor}${c.texto}', insiste: 3))
        .garantir();
    updateKeepAlive();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final c = Cores.de(context);
    final respostas = _respostas;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 9),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _Corpo(widget.x),
        if (widget.x.respostas != null)
          Padding(
            padding: const EdgeInsets.only(left: 38),
            child: Apertavel(
              onTap: _alternar,
              rotulo: _aberto ? 'Esconder respostas' : 'Ver respostas',
              child: ExcludeSemantics(
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  AnimatedRotation(
                    turns: _aberto ? .5 : 0,
                    duration: const Duration(milliseconds: 220),
                    child: Icon(Icons.keyboard_arrow_down_rounded,
                        size: 22, color: c.texto),
                  ),
                  const SizedBox(width: 4),
                  Text(_aberto ? 'Esconder respostas' : 'Ver respostas',
                      style: Letras.botao.copyWith(fontSize: 14)),
                ]),
              ),
            ),
          ),
        AnimatedSize(
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 260),
          curve: Movimento.curva,
          alignment: Alignment.topCenter,
          child: !_aberto || respostas == null
              ? const SizedBox(width: double.infinity)
              : Padding(
                  padding: const EdgeInsets.only(left: 38, top: 2),
                  child: _Respostas(respostas),
                ),
        ),
      ]),
    );
  }
}

class _Respostas extends StatelessWidget {
  const _Respostas(this.lista);

  final ListaPaginada<Comentario> lista;

  @override
  Widget build(BuildContext context) {
    final c = Cores.de(context);
    return ListenableBuilder(
      listenable: lista,
      builder: (context, _) =>
          Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        for (final (i, x) in lista.itens.indexed)
          Aparece(
            key: ValueKey('${x.autor}${x.texto}'),
            memoria: lista.memoria,
            chave: '${x.autor}${x.texto}',
            ordem: i % 10,
            child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: _Corpo(x)),
          ),
        if (lista.carregando) const _Esperando(),
        if (lista.erro != null)
          AvisoLeve(erroAmigavel(lista.erro!),
              acao: 'Tentar de novo',
              aoAgir: () => unawaited(lista.continuar()))
        else if (!lista.carregando && (lista.temMais || lista.cansou))
          Etiqueta(
              texto: 'Mais respostas',
              ativa: false,
              onTap: () => unawaited(lista.continuar()))
        else if (lista.vazia)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 8),
            child: Text('As respostas são de fora desse período.',
                style: Letras.detalhe.copyWith(color: c.textoSuave)),
          ),
      ]),
    );
  }
}

class _Corpo extends StatelessWidget {
  const _Corpo(this.x);

  final Comentario x;

  @override
  Widget build(BuildContext context) {
    final c = Cores.de(context);
    final suave = Letras.detalhe.copyWith(color: c.textoSuave);
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _Foto(x),
      const SizedBox(width: 12),
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text.rich(
            TextSpan(children: [
              TextSpan(
                  text: x.autor,
                  style: x.doCanal
                      ? TextStyle(
                          color: c.destaque, fontWeight: FontWeight.w600)
                      : null),
              if (x.quando.isNotEmpty) TextSpan(text: ', ${x.quando}'),
            ]),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: suave,
          ),
          const SizedBox(height: 2),
          Text(x.texto, style: const TextStyle(fontSize: 15, height: 1.35)),
          if (x.curtidas.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Semantics(
                label: '${x.curtidas} curtidas',
                child: ExcludeSemantics(
                  child: Row(mainAxisSize: MainAxisSize.min, children: [
                    Icon(Icons.thumb_up_outlined,
                        size: 15, color: c.textoSuave),
                    const SizedBox(width: 6),
                    Text(x.curtidas, style: suave),
                  ]),
                ),
              ),
            ),
        ]),
      ),
    ]);
  }
}

/// A foto de quem comentou, ou a inicial enquanto ela não vem.
class _Foto extends StatelessWidget {
  const _Foto(this.x);

  final Comentario x;

  @override
  Widget build(BuildContext context) {
    final inicial = _Inicial(x.autor);
    final foto = x.foto;
    if (foto == null) return inicial;
    return ExcludeSemantics(
      child: SizedBox.square(
        dimension: 34,
        child: Stack(children: [
          inicial,
          ClipOval(
            child: Image.network('$foto',
                width: 34,
                height: 34,
                fit: BoxFit.cover,
                errorBuilder: (_, __, ___) => const SizedBox.shrink()),
          ),
        ]),
      ),
    );
  }
}

class _Inicial extends StatelessWidget {
  const _Inicial(this.nome);

  final String nome;

  static const _cores = [
    Color(0xFF7A3B4E),
    Color(0xFF2F5B70),
    Color(0xFF4D5A2E),
    Color(0xFF6B4A23),
    Color(0xFF514080),
    Color(0xFF2C6156),
  ];

  @override
  Widget build(BuildContext context) {
    final limpo = nome.replaceFirst('@', '').trim();
    return ExcludeSemantics(
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _cores[nome.hashCode.abs() % _cores.length]),
        child: Text(limpo.isEmpty ? '?' : limpo.characters.first.toUpperCase(),
            style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w600)),
      ),
    );
  }
}
