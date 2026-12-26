import 'package:flutter/widgets.dart';

import '../dados/catalogo.dart';
import '../dados/fonte_de_videos.dart';
import '../player/reprodutor.dart';
import '../recomendar/recomendador.dart';
import 'guardado.dart';
import 'listas.dart';

/// Canal aberto por cima das abas.
typedef CanalAberto = ({String id, String nome});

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
  }

  final Ajustes ajustes;
  final Biblioteca biblioteca;
  final Catalogo catalogo;
  final Reprodutor reprodutor;
  final Recomendador recomendador;
  late final EstadoDoInicio inicio;

  final aba = ValueNotifier(0);
  final canal = ValueNotifier<CanalAberto?>(null);

  /// Id da playlist aberta. O canal pode abrir por cima dela.
  final playlist = ValueNotifier<String?>(null);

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
