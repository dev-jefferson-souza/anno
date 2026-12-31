import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:videos/dados/filtro_ano.dart';
import 'package:videos/dados/fonte_de_videos.dart';
import 'package:videos/estado/anno.dart';
import 'package:videos/estado/guardado.dart';
import 'package:videos/player/reprodutor.dart';

import 'apoio.dart';

class _CatalogoControlado extends CatalogoFalso {
  int pedidosDeRelacionados = 0;
  final travas = <String, Completer<List<ItemVideo>>>{};

  @override
  Future<List<ItemVideo>> relacionados(ItemVideo item, Periodo p) {
    pedidosDeRelacionados++;
    final trava = travas[item.id];
    if (trava != null) return trava.future;
    return super.relacionados(item, p);
  }
}

Future<({Anno anno, _CatalogoControlado catalogo, ReprodutorFalso reprodutor})>
    _montar() async {
  SharedPreferences.setMockInitialValues({});
  final prefs = await SharedPreferences.getInstance();
  final catalogo = _CatalogoControlado();
  final reprodutor = ReprodutorFalso();
  final anno = Anno(
    ajustes: Ajustes(prefs),
    biblioteca: Biblioteca(prefs),
    catalogo: catalogo,
    reprodutor: reprodutor,
  );
  return (anno: anno, catalogo: catalogo, reprodutor: reprodutor);
}

Future<void> _esgotarMicrotasks() async {
  for (var i = 0; i < 6; i++) {
    await Future<void>.delayed(Duration.zero);
  }
}

void main() {
  test('completa a fila ao tocar a última música sem abrir TelaDoPlayer',
      () async {
    final (:anno, :catalogo, :reprodutor) = await _montar();

    await anno.tocar(musicas.first, [musicas.first]);
    await _esgotarMicrotasks();

    expect(proximos(reprodutor), isNotEmpty);
    expect(proximos(reprodutor).length, lessThanOrEqualTo(8));
    expect(catalogo.pedidosDeRelacionados, 1);

    // Continua tocando outra música ao avançar da última original.
    await reprodutor.skipToNext();
    expect(reprodutor.atual.value?.id, isNot(musicas.first.id));
  });

  test('não busca duas vezes quando a tela do player pede a mesma lista',
      () async {
    final (:anno, :catalogo, :reprodutor) = await _montar();
    final trava = Completer<List<ItemVideo>>();
    catalogo.travas[musicas.first.id] = trava;

    await anno.tocar(musicas.first, [musicas.first]);
    // Simula a TelaDoPlayer abrindo enquanto o preenchimento já está em voo.
    final lista = anno.relacionadosDe(musicas.first)..garantir();
    expect(lista.carregando, isTrue);

    trava.complete(musicas.skip(1).toList());
    await _esgotarMicrotasks();

    expect(catalogo.pedidosDeRelacionados, 1);
    expect(proximos(reprodutor), isNotEmpty);
  });

  test('não completa a fila se a música mudou durante a espera', () async {
    final (:anno, :catalogo, :reprodutor) = await _montar();
    final trava = Completer<List<ItemVideo>>();
    catalogo.travas[musicas.first.id] = trava;

    await anno.tocar(musicas.first, [musicas.first]);
    expect(catalogo.pedidosDeRelacionados, 1);

    // Troca para outra música com fila cheia antes de a busca anterior voltar.
    final filaNova = [outros[0], outros[1], outros[2], outros[3]];
    await anno.tocar(outros[0], filaNova);

    trava.complete(musicas.skip(1).toList());
    await _esgotarMicrotasks();

    expect(
      [for (final v in reprodutor.fila.value) v.id],
      [for (final v in filaNova) v.id],
    );
  });

  test('com repetir fila ou repetir uma, não completa a fila', () async {
    final (:anno, :catalogo, :reprodutor) = await _montar();

    reprodutor.mudarRepeticao(Repetir.fila);
    await anno.tocar(musicas.first, [musicas.first]);
    await _esgotarMicrotasks();
    expect(proximos(reprodutor), isEmpty);
    expect(catalogo.pedidosDeRelacionados, 0);

    reprodutor.mudarRepeticao(Repetir.uma);
    await anno.tocar(musicas[1], [musicas[1]]);
    await _esgotarMicrotasks();
    expect(proximos(reprodutor), isEmpty);
    expect(catalogo.pedidosDeRelacionados, 0);

    // Ao desligar a repetição, volta a completar a fila.
    reprodutor.mudarRepeticao(Repetir.nao);
    await _esgotarMicrotasks();
    expect(proximos(reprodutor), isNotEmpty);
    expect(catalogo.pedidosDeRelacionados, 1);
  });

  test('não busca relacionados se o vídeo falhou e não começou a tocar',
      () async {
    final (:anno, :catalogo, :reprodutor) = await _montar();

    reprodutor
      ..fila.value = [musicas.first]
      ..tocando.value = false
      ..erro.value = 'O YouTube pediu verificação nesta rede.'
      ..atual.value = musicas.first;
    await _esgotarMicrotasks();

    expect(catalogo.pedidosDeRelacionados, 0);
    expect(proximos(reprodutor), isEmpty);

    // Assim que começa a tocar sem erro, completa a fila normalmente.
    reprodutor
      ..erro.value = null
      ..tocando.value = true;
    await _esgotarMicrotasks();

    expect(catalogo.pedidosDeRelacionados, 1);
    expect(proximos(reprodutor), isNotEmpty);
  });
}
