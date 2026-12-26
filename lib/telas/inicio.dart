import 'dart:async';

import 'package:flutter/material.dart';

import '../componentes/basicos.dart';
import '../componentes/lista.dart';
import '../componentes/movimento.dart';
import '../componentes/video.dart';
import '../dados/categorias.dart';
import '../dados/fonte_de_videos.dart';
import '../estado/anno.dart';
import '../estado/listas.dart';
import '../tema/tema.dart';
import 'ajustes.dart';
import 'ano.dart';
import 'categorias.dart';

class TelaDeInicio extends StatelessWidget {
  const TelaDeInicio({super.key});

  @override
  Widget build(BuildContext context) {
    final anno = Anno.de(context);
    return ListenableBuilder(
      listenable:
          Listenable.merge([anno.ajustes, anno.inicio, anno.biblioteca]),
      builder: (context, _) {
        final periodo = anno.ajustes.periodo;
        final ligadas = anno.ajustes.ligadas;
        final escolhida =
            ligadas.where((c) => c.id == anno.inicio.categoria).firstOrNull;
        final maisVistos = anno.ajustes.maisVistos;
        return Column(children: [
          SizedBox(height: MediaQuery.paddingOf(context).top + 8),
          Aparece(child: _Topo(rotulo: periodo.titulo)),
          Aparece(ordem: 1, child: _Badges(ligadas: ligadas)),
          AnimatedSize(
            duration: MediaQuery.disableAnimationsOf(context)
                ? Duration.zero
                : const Duration(milliseconds: 260),
            curve: Movimento.curva,
            alignment: Alignment.topCenter,
            child: escolhida == null
                ? const SizedBox(width: double.infinity)
                : const Aparece(child: _OrdemDaLista()),
          ),
          Expanded(
            child: TrocaAnimada(
              chave: '${periodo.titulo} ${escolhida?.id} '
                  '${escolhida != null && maisVistos}',
              child: RefreshIndicator(
                color: Cores.de(context).destaque,
                backgroundColor: Cores.de(context).elevada,
                onRefresh: () async {
                  final mudou = await anno.inicio.atualizar();
                  if (!mudou && context.mounted) {
                    avisar(context,
                        'Não deu para atualizar agora. Tente daqui a pouco.');
                  }
                },
                child: escolhida == null
                    ? _Tudo(ligadas: ligadas)
                    : CustomScrollView(
                        key: PageStorageKey(
                            'categoria ${escolhida.id} $maisVistos'),
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          SliverDeVideos(
                              maisVistos
                                  ? anno.inicio.maisVistos(escolhida)
                                  : anno.inicio.lista(escolhida),
                              recomenda: true,
                              vazio: 'Nada de ${escolhida.nome} nesse '
                                  'período. Tente outro ano.'),
                          const SliverToBoxAdapter(
                              child: SizedBox(height: Medidas.reservaDoDock)),
                        ],
                      ),
              ),
            ),
          ),
        ]);
      },
    );
  }
}

/// Recomendados ou, do maior para o menor, os mais vistos.
class _OrdemDaLista extends StatelessWidget {
  const _OrdemDaLista();

  @override
  Widget build(BuildContext context) {
    final a = Anno.de(context).ajustes;
    return ListenableBuilder(
      listenable: a,
      builder: (context, _) => Padding(
        padding:
            const EdgeInsets.fromLTRB(Medidas.margem, 0, Medidas.margem, 8),
        child: Row(children: [
          for (final v in const [false, true]) ...[
            if (v) const SizedBox(width: 6),
            Etiqueta(
                texto: v ? 'Mais vistos' : 'Recomendados',
                ativa: a.maisVistos == v,
                discreta: true,
                onTap: () => a.maisVistos = v),
          ],
        ]),
      ),
    );
  }
}

class _Topo extends StatelessWidget {
  const _Topo({required this.rotulo});

  final String rotulo;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(left: Medidas.margem, right: 16),
        child: Row(children: [
          Expanded(
              child: Align(
                  alignment: Alignment.centerLeft,
                  child: Apertavel(
                    onTap: () => abrirAno(context),
                    rotulo: '$rotulo. Mudar o ano',
                    child: ExcludeSemantics(
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Flexible(
                          child: FittedBox(
                              fit: BoxFit.scaleDown,
                              alignment: Alignment.centerLeft,
                              child: Text(rotulo, style: Letras.titulo)),
                        ),
                        const SizedBox(width: 10),
                        Container(
                          width: 28,
                          height: 28,
                          decoration: BoxDecoration(
                              color: Cores.de(context).badge,
                              shape: BoxShape.circle),
                          child: const Icon(Icons.keyboard_arrow_down_rounded,
                              size: 22),
                        ),
                      ]),
                    ),
                  ))),
          const SizedBox(width: 12),
          BotaoRedondo(
              icone: Icons.tune_rounded,
              rotulo: 'Ajustes',
              lado: 46,
              onTap: () => abrirAjustes(context)),
        ]),
      );
}

class _Badges extends StatelessWidget {
  const _Badges({required this.ligadas});

  final List<Categoria> ligadas;

  @override
  Widget build(BuildContext context) {
    final inicio = Anno.de(context).inicio;
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding:
          const EdgeInsets.fromLTRB(Medidas.margem, 12, Medidas.margem, 14),
      child: Row(children: [
        Etiqueta(
            texto: 'Tudo',
            ativa: inicio.categoria == null,
            onTap: () => inicio.categoria = null),
        for (final c in ligadas) ...[
          const SizedBox(width: 8),
          Etiqueta(
              texto: c.nome,
              ativa: inicio.categoria == c.id,
              onTap: () => inicio.categoria = c.id),
        ],
        const SizedBox(width: 8),
        BotaoRedondo(
            icone: Icons.add_rounded,
            rotulo: 'Escolher categorias',
            lado: 44,
            onTap: () => abrirCategorias(context)),
      ]),
    );
  }
}

/// Seção sem vídeo some. Se algo falhou ou nada apareceu, a tela diz.
class _SeNadaApareceu extends StatelessWidget {
  const _SeNadaApareceu(this.listas);

  final List<ListaPaginada<ItemVideo>> listas;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
        listenable: Listenable.merge(listas),
        builder: (context, _) {
          final falhas = [
            for (final l in listas)
              if (l.erro != null && !l.carregando && l.itens.isEmpty) l
          ];
          if (falhas.isNotEmpty) {
            return AvisoLeve(erroAmigavel(falhas.first.erro!),
                acao: 'Tentar de novo', aoAgir: () {
              for (final l in falhas) {
                unawaited(l.continuar());
              }
            });
          }
          return listas.every((l) => l.vazia)
              ? Aviso('Nada encontrado com esse filtro.',
                  acao: 'Mudar o filtro', aoAgir: () => abrirAno(context))
              : const SizedBox.shrink();
        },
      );
}

class _Tudo extends StatelessWidget {
  const _Tudo({required this.ligadas});

  final List<Categoria> ligadas;

  @override
  Widget build(BuildContext context) {
    final inicio = Anno.de(context).inicio;
    final musica = ligadas.where((c) => c.ehMusica).firstOrNull;
    final outras = [
      for (final c in ligadas)
        if (!c.ehMusica) c
    ];
    final recomendados = inicio.recomendados;
    if (ligadas.isEmpty) {
      return ListView(children: [
        Aviso('Nenhuma categoria ligada.',
            acao: 'Escolher categorias',
            aoAgir: () => abrirCategorias(context)),
      ]);
    }
    final secoes = <Widget>[
      if (outras.isNotEmpty) _Destaque(inicio.lista(outras.first)),
      if (musica != null) _ParaOuvir(inicio.lista(musica)),
      if (recomendados != null)
        _Secao('Para você', recomendados, quantos: 5, pular: 0),
      for (final (i, c) in outras.indexed)
        _Secao(c.nome, inicio.lista(c),
            quantos: 4,
            pular: i == 0 ? 1 : 0,
            verMais: () => inicio.categoria = c.id),
      _SeNadaApareceu([for (final c in ligadas) inicio.lista(c)]),
    ];
    // Cada seção só busca quando a rolagem chega perto dela.
    return ListView.builder(
      key: const PageStorageKey('tudo'),
      physics: const AlwaysScrollableScrollPhysics(),
      cacheExtent: 120,
      padding: const EdgeInsets.only(bottom: Medidas.reservaDoDock),
      itemCount: secoes.length,
      itemBuilder: (context, i) => secoes[i],
    );
  }
}

class _Destaque extends StatelessWidget {
  const _Destaque(this.lista);

  final ListaPaginada<ItemVideo> lista;

  @override
  Widget build(BuildContext context) {
    lista.garantir();
    return ListenableBuilder(
      listenable: lista,
      builder: (context, _) {
        final b = Anno.de(context).biblioteca;
        final v = lista.itens.where((v) => !b.escondido(v.id)).firstOrNull;
        if (v != null) {
          return Aparece(
            memoria: lista.memoria,
            chave: 'destaque',
            child: CartaoDeDestaque(v,
                onTap: () => Anno.de(context).tocar(v, b.semEscondidos(lista.itens))),
          );
        }
        if (lista.erro != null) {
          return Aviso(erroAmigavel(lista.erro!),
              acao: 'Tentar de novo', aoAgir: lista.recarregar);
        }
        return lista.vazia
            ? const SizedBox.shrink()
            : _Vulto(
                height: 252,
                margem: const EdgeInsets.symmetric(horizontal: Medidas.margem),
                canto: Medidas.cantoGrande);
      },
    );
  }
}

class _ParaOuvir extends StatelessWidget {
  const _ParaOuvir(this.lista);

  final ListaPaginada<ItemVideo> lista;

  @override
  Widget build(BuildContext context) {
    lista.garantir();
    return ListenableBuilder(
      listenable: lista,
      builder: (context, _) {
        if (lista.vazia || (lista.erro != null && lista.itens.isEmpty)) {
          return const SizedBox.shrink();
        }
        final b = Anno.de(context).biblioteca;
        final itens =
            lista.itens.where((v) => !b.escondido(v.id)).take(12).toList();
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const _Titulo('Para ouvir'),
          SizedBox(
            height: 246,
            child: ListView.separated(
              // Sem chave própria, dividiria a posição guardada com a lista da
              // tela e voltaria rolada até o fim.
              key: PageStorageKey('ouvir ${identityHashCode(lista)}'),
              scrollDirection: Axis.horizontal,
              clipBehavior: Clip.none,
              padding: const EdgeInsets.symmetric(horizontal: Medidas.margem),
              itemCount: itens.isEmpty ? 4 : itens.length,
              separatorBuilder: (_, __) => const SizedBox(width: Medidas.vao),
              itemBuilder: (context, i) => itens.isEmpty
                  ? const Align(
                      alignment: Alignment.topCenter,
                      child: _Vulto(
                          width: CartaoDeMusica.largura,
                          height: CartaoDeMusica.largura,
                          canto: Medidas.canto))
                  : Aparece(
                      memoria: lista.memoria,
                      chave: 'ouvir ${itens[i].id}',
                      ordem: i,
                      child: CartaoDeMusica(itens[i],
                          onTap: () =>
                              Anno.de(context).tocar(
                                  itens[i], b.semEscondidos(lista.itens))),
                    ),
            ),
          ),
        ]);
      },
    );
  }
}

class _Secao extends StatelessWidget {
  const _Secao(this.nome, this.lista,
      {required this.quantos, required this.pular, this.verMais});

  final String nome;
  final ListaPaginada<ItemVideo> lista;
  final int quantos;

  /// O primeiro da primeira seção já está no destaque.
  final int pular;
  final VoidCallback? verMais;

  @override
  Widget build(BuildContext context) {
    lista.garantir();
    return ListenableBuilder(
      listenable: lista,
      builder: (context, _) {
        final b = Anno.de(context).biblioteca;
        final itens = lista.itens
            .skip(pular)
            .where((v) => !b.escondido(v.id))
            .take(quantos)
            .toList();
        if (itens.isEmpty && !lista.carregando && lista.comecou) {
          return const SizedBox.shrink();
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _Titulo(nome, verMais: verMais),
          if (itens.isEmpty)
            for (var i = 0; i < 3; i++) const LinhaCarregando()
          else
            for (final (i, v) in itens.indexed)
              Aparece(
                key: ValueKey(v.id),
                memoria: lista.memoria,
                chave: 'secao ${v.id}',
                ordem: i,
                child: LinhaDeVideo(v,
                    onTap: () => Anno.de(context)
                        .tocar(v, b.semEscondidos(lista.itens))),
              ),
        ]);
      },
    );
  }
}

class _Titulo extends StatelessWidget {
  const _Titulo(this.texto, {this.verMais});

  final String texto;
  final VoidCallback? verMais;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.fromLTRB(Medidas.margem, 22, 12, 6),
        child: Row(children: [
          Expanded(child: Text(texto, style: Letras.secao)),
          if (verMais != null)
            Apertavel(
              onTap: verMais,
              rotulo: 'Ver mais de $texto',
              child: ExcludeSemantics(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text('Ver mais',
                      style: Letras.detalhe.copyWith(
                          fontWeight: FontWeight.w600,
                          color: Cores.de(context).textoSuave)),
                ),
              ),
            )
          else
            const SizedBox(height: Medidas.toque),
        ]),
      );
}

/// Lugar guardado enquanto carrega.
class _Vulto extends StatelessWidget {
  const _Vulto(
      {this.width,
      required this.height,
      required this.canto,
      this.margem = EdgeInsets.zero});

  final double? width;
  final double height;
  final double canto;
  final EdgeInsets margem;

  @override
  Widget build(BuildContext context) => Container(
        width: width,
        height: height,
        margin: margem,
        decoration: BoxDecoration(
            color: Cores.de(context).badge.withValues(alpha: .6),
            borderRadius: BorderRadius.circular(canto)),
      );
}
