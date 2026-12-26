import 'package:flutter/material.dart';

import '../dados/fonte_de_videos.dart';
import '../estado/anno.dart';
import '../estado/listas.dart';
import '../tema/tema.dart';
import 'basicos.dart';
import 'movimento.dart';
import 'video.dart';

/// Vídeos em lista, com carregamento ao chegar perto do fim.
class SliverDeVideos extends StatelessWidget {
  const SliverDeVideos(this.lista, {super.key, required this.vazio});

  final ListaPaginada<ItemVideo> lista;
  final String vazio;

  @override
  Widget build(BuildContext context) {
    lista.garantir();
    return ListenableBuilder(
      listenable: lista,
      builder: (context, _) {
        final itens = lista.itens;
        if (itens.isEmpty) {
          return SliverToBoxAdapter(
            child: lista.erro != null
                ? Aviso(erroAmigavel(lista.erro!),
                    acao: 'Tentar de novo', aoAgir: lista.recarregar)
                : lista.vazia
                    ? Aviso(vazio)
                    : Column(children: [
                        for (var i = 0; i < 6; i++) const LinhaCarregando()
                      ]),
          );
        }
        return SliverList.builder(
          itemCount: itens.length + (lista.carregando ? 1 : 0),
          itemBuilder: (context, i) {
            if (i >= itens.length) return const LinhaCarregando();
            if (i >= itens.length - 4 && lista.temMais) {
              WidgetsBinding.instance
                  .addPostFrameCallback((_) => lista.mais());
            }
            final v = itens[i];
            return Aparece(
              key: ValueKey(v.id),
              memoria: lista.memoria,
              chave: v.id,
              ordem: i % 20,
              child: LinhaDeVideo(v,
                  onTap: () => Anno.de(context).tocar(v, lista.itens)),
            );
          },
        );
      },
    );
  }
}

class LinhaCarregando extends StatelessWidget {
  const LinhaCarregando({super.key, this.compacta = false});

  final bool compacta;

  @override
  Widget build(BuildContext context) {
    final cor = Cores.de(context).badge.withValues(alpha: .6);
    Widget barra(double fator) => FractionallySizedBox(
          widthFactor: fator,
          child: Container(
              height: 12,
              decoration: BoxDecoration(
                  color: cor, borderRadius: BorderRadius.circular(6))),
        );
    final largura = compacta ? 104.0 : 138.0;
    return ExcludeSemantics(
      child: Padding(
        padding: EdgeInsets.symmetric(
            horizontal: compacta ? 24 : Medidas.margem, vertical: 7),
        child: Row(children: [
          Container(
              width: largura,
              height: largura * 9 / 16 + 2,
              decoration: BoxDecoration(
                  color: cor,
                  borderRadius: BorderRadius.circular(Medidas.cantoMenor))),
          const SizedBox(width: Medidas.vao),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [barra(.9), const SizedBox(height: 8), barra(.5)])),
        ]),
      ),
    );
  }
}
