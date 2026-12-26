import 'package:flutter/material.dart';

import '../estado/anno.dart';
import '../telas/player.dart';
import '../tema/tema.dart';
import 'basicos.dart';
import 'capa.dart';
import 'movimento.dart';

class Dock extends StatelessWidget {
  const Dock({super.key});

  @override
  Widget build(BuildContext context) {
    final c = Cores.de(context);
    // Com o teclado aberto o dock só atrapalha.
    if (MediaQuery.viewInsetsOf(context).bottom > 0) {
      return const SizedBox.shrink();
    }
    return DecoratedBox(
      decoration: BoxDecoration(
        gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: const [0, .7],
            colors: [c.fundo.withValues(alpha: 0), c.fundo]),
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(
            12, 26, 12, 12 + MediaQuery.paddingOf(context).bottom),
        child: const Column(
            mainAxisSize: MainAxisSize.min,
            children: [_Flutuante(), SizedBox(height: 10), _Menu()]),
      ),
    );
  }
}

class _Flutuante extends StatelessWidget {
  const _Flutuante();

  @override
  Widget build(BuildContext context) {
    final r = Anno.de(context).reprodutor;
    final c = Cores.de(context);
    return ValueListenableBuilder(
      valueListenable: r.atual,
      builder: (context, v, _) {
        if (v == null) return const SizedBox.shrink();
        return Aparece(
          child: TomDaCapa(
            video: v,
            builder: (context, tom) => Container(
              height: 68,
              decoration: BoxDecoration(
                color: tom,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(color: c.brilhoDaBorda),
                boxShadow: sombraAlta(c),
              ),
              clipBehavior: Clip.antiAlias,
              child: Stack(children: [
                Row(children: [
                  Expanded(
                    child: Apertavel(
                      onTap: () => abrirPlayer(context),
                      garantirToque: false,
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(10, 9, 6, 9),
                        child: Row(children: [
                          SizedBox.square(
                              dimension: 48, child: Capa(v, canto: 15)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(v.titulo,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style:
                                          Letras.item.copyWith(color: c.texto)),
                                  Text(v.canal,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: Letras.detalhe
                                          .copyWith(color: c.textoDoFlutuante)),
                                ]),
                          ),
                        ]),
                      ),
                    ),
                  ),
                  BotaoTocar(lado: 48, tamanho: 30, cor: c.texto),
                  BotaoRedondo(
                      icone: Icons.skip_next_rounded,
                      rotulo: 'Próximo',
                      lado: 44,
                      tamanho: 28,
                      fundo: Colors.transparent,
                      cor: c.texto,
                      onTap: r.skipToNext),
                  const SizedBox(width: 6),
                ]),
                Positioned(
                    left: 22,
                    right: 22,
                    bottom: 0,
                    child: IgnorePointer(
                      child: ListenableBuilder(
                        listenable: Listenable.merge([r.posicao, r.duracao]),
                        builder: (context, _) {
                          final d = r.duracao.value.inMilliseconds;
                          return ClipRRect(
                            borderRadius: BorderRadius.circular(3),
                            child: LinearProgressIndicator(
                              minHeight: 3,
                              color: c.texto,
                              backgroundColor: c.trilho,
                              value: d <= 0
                                  ? 0
                                  : (r.posicao.value.inMilliseconds / d)
                                      .clamp(0, 1)
                                      .toDouble(),
                            ),
                          );
                        },
                      ),
                    )),
              ]),
            ),
          ),
        );
      },
    );
  }
}

/// Tocar e pausar, com espera enquanto carrega.
class BotaoTocar extends StatelessWidget {
  const BotaoTocar(
      {super.key,
      required this.lado,
      required this.tamanho,
      this.cor = Colors.white});

  final double lado;
  final double tamanho;
  final Color cor;

  @override
  Widget build(BuildContext context) {
    final r = Anno.de(context).reprodutor;
    return ListenableBuilder(
      listenable: Listenable.merge([r.tocando, r.carregando]),
      builder: (context, _) {
        if (r.carregando.value) {
          return SizedBox.square(
            dimension: lado,
            child: Center(
              child: SizedBox.square(
                dimension: tamanho * .7,
                child: CircularProgressIndicator(strokeWidth: 2.6, color: cor),
              ),
            ),
          );
        }
        final toca = r.tocando.value;
        return BotaoRedondo(
          icone: toca ? Icons.pause_rounded : Icons.play_arrow_rounded,
          rotulo: toca ? 'Pausar' : 'Tocar',
          lado: lado,
          tamanho: tamanho,
          fundo: Colors.transparent,
          cor: cor,
          onTap: toca ? r.pause : r.play,
        );
      },
    );
  }
}

class _Menu extends StatelessWidget {
  const _Menu();

  static const _abas = [
    (Icons.home_rounded, 'Início'),
    (Icons.search_rounded, 'Busca'),
    (Icons.library_music_rounded, 'Sua lista'),
  ];

  @override
  Widget build(BuildContext context) {
    final anno = Anno.de(context);
    final c = Cores.de(context);
    return Container(
      padding: const EdgeInsets.all(6),
      decoration: BoxDecoration(
          color: c.elevada,
          borderRadius: BorderRadius.circular(32),
          border: Border.all(color: c.brilhoDaBorda),
          boxShadow: sombraAlta(c)),
      child: ListenableBuilder(
        listenable: Listenable.merge([anno.aba, anno.canal]),
        builder: (context, _) => Row(mainAxisSize: MainAxisSize.min, children: [
          for (final (i, (icone, nome)) in _abas.indexed)
            Apertavel(
              rotulo: nome,
              selecionado: anno.aba.value == i,
              onTap: () {
                anno.canal.value = null;
                anno.playlist.value = null;
                anno.aba.value = i;
              },
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 280),
                curve: Movimento.curva,
                height: 50,
                padding: const EdgeInsets.symmetric(horizontal: 18),
                decoration: BoxDecoration(
                    color: anno.aba.value == i ? c.texto : Colors.transparent,
                    borderRadius: BorderRadius.circular(25)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(icone,
                      size: 24,
                      color: anno.aba.value == i ? c.fundo : c.textoSuave),
                  AnimatedSize(
                    duration: const Duration(milliseconds: 280),
                    curve: Movimento.curva,
                    child: anno.aba.value == i
                        ? Padding(
                            padding: const EdgeInsets.only(left: 8),
                            child: ExcludeSemantics(
                              child: Text(nome,
                                  style: Letras.botao.copyWith(color: c.fundo)),
                            ),
                          )
                        : const SizedBox.shrink(),
                  ),
                ]),
              ),
            ),
        ]),
      ),
    );
  }
}
