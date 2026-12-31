import 'dart:async';

import 'package:flutter/widgets.dart';

import '../dados/catalogo.dart';
import '../dados/filtro_ano.dart';
import '../dados/fonte_de_videos.dart';
import '../player/reprodutor.dart';
import '../recomendar/recomendador.dart';
import 'guardado.dart';
import 'listas.dart';

/// Canal aberto por cima das abas.
typedef CanalAberto = ({String id, String nome});

/// As partes de "Sua lista".
enum SecaoDaLista {
  favoritos('Favoritos'),
  playlists('Playlists'),
  historico('Histórico');

  const SecaoDaLista(this.nome);
  final String nome;
}

/// Tudo que as telas usam, num lugar só.
class Anno {
  Anno({
    required this.ajustes,
    required this.biblioteca,
    required this.catalogo,
    required this.reprodutor,
    Catalogo? catalogoDoRecomendador,
  }) : recomendador =
            Recomendador(catalogoDoRecomendador ?? catalogo, biblioteca) {
    inicio = EstadoDoInicio(recomendador, ajustes, biblioteca);
    reprodutor.atual.addListener(_aoMudarMusica);
    reprodutor.tocando.addListener(_aoMudarMusica);
    reprodutor.repetir.addListener(_aoMudarMusica);
  }

  final Ajustes ajustes;
  final Biblioteca biblioteca;
  final Catalogo catalogo;
  final Reprodutor reprodutor;
  final Recomendador recomendador;
  late final EstadoDoInicio inicio;

  final aba = ValueNotifier(0);

  /// Fica aqui para voltar de uma playlist ao mesmo lugar.
  SecaoDaLista secao = SecaoDaLista.favoritos;
  final canal = ValueNotifier<CanalAberto?>(null);

  /// Id da playlist aberta. O canal pode abrir por cima dela.
  final playlist = ValueNotifier<String?>(null);

  String? _idRelacionados;
  Periodo? _periodoRelacionados;
  ListaPaginada<ItemVideo>? _relacionados;
  bool _completouParaAtual = false;

  /// Recomendados para [v]. Compartilhados com a tela do player para não
  /// buscar duas vezes a mesma lista.
  ListaPaginada<ItemVideo> relacionadosDe(ItemVideo v) {
    final p = ajustes.periodo;
    if (_idRelacionados == v.id &&
        _periodoRelacionados == p &&
        _relacionados != null) {
      return _relacionados!;
    }
    _idRelacionados = v.id;
    _periodoRelacionados = p;
    _completouParaAtual = false;
    return _relacionados = listaDeVideos(() => recomendador.emSequencia(v, p));
  }

  void _aoMudarMusica() => unawaited(_completarFilaSePrecisar());

  /// Mantém a música tocando quando a fila acaba, mesmo com o player fechado.
  /// Só busca depois que o som começa, para não gastar pedidos quando um vídeo
  /// falha.
  Future<void> _completarFilaSePrecisar() async {
    final v = reprodutor.atual.value;
    if (v == null ||
        !reprodutor.tocando.value ||
        reprodutor.erro.value != null ||
        reprodutor.repetir.value != Repetir.nao) {
      return;
    }
    if (proximos(reprodutor).length >= 3) return;
    final lista = relacionadosDe(v);
    if (_completouParaAtual) return;
    if (!lista.comecou) {
      await lista.recarregar();
    } else if (lista.carregando) {
      await _esperarCarregar(lista);
    }
    if (reprodutor.atual.value?.id != v.id ||
        !reprodutor.tocando.value ||
        reprodutor.erro.value != null ||
        reprodutor.repetir.value != Repetir.nao ||
        proximos(reprodutor).length >= 3 ||
        _completouParaAtual ||
        lista.itens.isEmpty) {
      return;
    }
    _completouParaAtual = true;
    reprodutor.completarFila(lista.itens.take(8).toList());
  }

  Future<void> _esperarCarregar(ListaPaginada<ItemVideo> lista) {
    if (!lista.carregando) return Future.value();
    final fim = Completer<void>();
    void ouvir() {
      if (!lista.carregando && !fim.isCompleted) {
        lista.removeListener(ouvir);
        fim.complete();
      }
    }

    lista.addListener(ouvir);
    return fim.future;
  }

  Future<void> tocar(ItemVideo v, List<ItemVideo> fila) =>
      reprodutor.tocar(v, fila, modo: ajustes.modoPara(v));

  static Anno de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AnnoEscopo>()!.anno;
}

class AnnoEscopo extends InheritedWidget {
  const AnnoEscopo({super.key, required this.anno, required super.child});

  final Anno anno;

  @override
  bool updateShouldNotify(AnnoEscopo antigo) => antigo.anno != anno;
}
