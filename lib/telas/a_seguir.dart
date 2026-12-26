import 'dart:async';

import 'package:flutter/material.dart';

import '../componentes/basicos.dart';
import '../componentes/lista.dart';
import '../componentes/movimento.dart';
import '../componentes/ordenar_lista.dart';
import '../componentes/tela_toda.dart';
import '../componentes/video.dart';
import '../dados/fonte_de_videos.dart';
import '../estado/anno.dart';
import '../estado/listas.dart';
import '../player/reprodutor.dart';
import '../tema/tema.dart';

/// A fila na tela toda. Acompanha a música: quando troca, [relacionados] diz
/// quais são os da nova.
Future<void> abrirASeguir(BuildContext context,
    ListaPaginada<ItemVideo> Function(ItemVideo) relacionados) {
  final atual = Anno.de(context).reprodutor.atual;
  Widget comAtual(Widget Function(ItemVideo v) monta) =>
      ValueListenableBuilder<ItemVideo?>(
        valueListenable: atual,
        builder: (_, v, __) => v == null ? const SizedBox.shrink() : monta(v),
      );
  return abrirTelaToda(
    context,
    titulo: 'A seguir',
    fechar: 'Fechar A seguir',
    detalhe: comAtual((v) => Text('Tocando ${v.titulo}')),
    corpo: comAtual(
        (v) => TrocaAnimada(chave: v.id, child: ListaASeguir(relacionados(v)))),
  );
}

/// A fila, que dá para arrastar, e os recomendados embaixo dela.
class ListaASeguir extends StatelessWidget {
  const ListaASeguir(this.relacionados, {super.key});

  final ListaPaginada<ItemVideo> relacionados;

  void _pedirMais() {
    if (!relacionados.temMais || relacionados.carregando) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => relacionados.mais());
  }

  @override
  Widget build(BuildContext context) {
    final anno = Anno.de(context);
    final r = anno.reprodutor;
    relacionados.garantir();
    return ListenableBuilder(
      listenable: Listenable.merge([r.fila, relacionados]),
      builder: (context, _) {
        final seguir = proximos(r);
        final naFila = {for (final v in r.fila.value) v.id};
        final outros = [
          for (final v in relacionados.itens)
            if (!naFila.contains(v.id)) v
        ];
        return ListaOrdenavel<ItemVideo>(
          itens: seguir,
          id: (v) => v.id,
          nome: (v) => v.titulo,
          altura: 82,
          beira: 48,
          padding: const EdgeInsets.only(top: 4),
          aoMover: r.moverNaFila,
          aoSegurar: (v) => unawaited(abrirOpcoes(context, v)),
          linha: (v) => Aparece(
            key: ValueKey('fila ${v.id}'),
            memoria: relacionados.memoria,
            chave: 'fila ${v.id}',
            ordem: seguir.indexOf(v) % 20,
            child: LinhaDeVideo(v,
                compacta: true,
                segurar: false,
                // Dentro da fila o modo escolhido na tela continua.
                onTap: () => r.tocar(v, r.fila.value)),
          ),
          depois: [
            if (outros.isNotEmpty)
              const SliverToBoxAdapter(
                child: Padding(
                    padding: EdgeInsets.fromLTRB(24, 18, 24, 6),
                    child: Text('Recomendados', style: Letras.secao)),
              ),
            SliverList.builder(
              itemCount: outros.length,
              itemBuilder: (context, i) {
                if (i >= outros.length - 4) _pedirMais();
                final v = outros[i];
                return SaiSeEsconder(v,
                    key: ValueKey('sai ${v.id}'),
                    child: Aparece(
                      key: ValueKey('rec ${v.id}'),
                      memoria: relacionados.memoria,
                      chave: 'rec ${v.id}',
                      ordem: i % 20,
                      child: LinhaDeVideo(v,
                          compacta: true,
                          onTap: () => anno.tocar(v, [
                                v,
                                ...anno.biblioteca.semEscondidos(
                                    outros.where((x) => x.id != v.id))
                              ])),
                    ));
              },
            ),
            // Só é montado quando a rolagem chega perto do fim.
            SliverList.builder(
              itemCount: 1,
              itemBuilder: (context, _) {
                _pedirMais();
                return Padding(
                  padding: EdgeInsets.only(
                      bottom: 30 + MediaQuery.viewPaddingOf(context).bottom),
                  child: outros.isEmpty && relacionados.carregando
                      ? Column(children: [
                          for (var i = 0; i < 3; i++)
                            const LinhaCarregando(compacta: true)
                        ])
                      : seguir.isEmpty && relacionados.vazia
                          ? const Aviso('Nada na fila.')
                          : RodapeDaLista(relacionados),
                );
              },
            ),
          ],
        );
      },
    );
  }
}
