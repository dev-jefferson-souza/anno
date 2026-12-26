// ignore_for_file: avoid_print
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:videos/dados/categorias.dart';
import 'package:videos/dados/filtro_ano.dart';
import 'package:videos/dados/fonte_de_videos.dart';
import 'package:videos/estado/guardado.dart';
import 'package:videos/recomendar/recomendador.dart';
import 'apoio.dart';

void main() {
  test('medida', () async {
    SharedPreferences.setMockInitialValues({});
    final b = Biblioteca(await SharedPreferences.getInstance());
    for (var i = 0; i < 60; i++) {
      final v = ItemVideo(id: 'v$i', titulo: 'Artista Qualquer $i - Música Número $i (Clipe Oficial)', canal: 'Canal $i', capa: Uri.parse('https://x.test'));
      b..registrar(v)..alternarFavorito(v);
    }
    final r = Recomendador(CatalogoFalso(), b);
    for (var n = 0; n < 4; n++) {
      final t = Stopwatch()..start();
      r.plano(categoriasPadrao.first, const Periodo(2017), 0);
      print('MEDIDA plano ${t.elapsedMicroseconds / 1000} ms');
    }
  });
}
