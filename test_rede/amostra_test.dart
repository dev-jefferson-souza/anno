// Consulta o YouTube de verdade. Não roda junto com os outros testes.
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:videos/dados/catalogo_youtube.dart';
import 'package:videos/dados/categorias.dart';
import 'package:videos/dados/filtro_ano.dart';
import 'package:videos/estado/guardado.dart';
import 'package:videos/recomendar/recomendador.dart';

void main() {
  test('amostra das recomendações', () async {
    SharedPreferences.setMockInitialValues({});
    final r = Recomendador(CatalogoYoutube(),
        Biblioteca(await SharedPreferences.getInstance()));
    const trap = Categoria('minha:trap', 'trap', ['trap'], propria: true);
    for (final (c, p) in [
      (trap, const Periodo(2017, somente: true)),
      (trap, const Periodo(2017)),
      (categoriasPadrao[0], const Periodo(2017)),
      (categoriasPadrao[1], const Periodo(2017, somente: true)),
      (categoriasPadrao[2], const Periodo(2017)),
      (categoriasPadrao[4], const Periodo(2017, somente: true)),
    ]) {
      // ignore: avoid_print
      print('AMOSTRA == ${c.nome}, ${p.rotulo}');
      try {
        final x = await r.daCategoria(c, p, 0);
        for (final v in x.itens.take(16)) {
          // ignore: avoid_print
          print('AMOSTRA ${v.visualizacoes} | ${v.dataTexto} | ${v.canal} | '
              '${v.titulo}');
        }
      } catch (e) {
        // ignore: avoid_print
        print('AMOSTRA falhou: $e');
      }
    }
  }, timeout: const Timeout(Duration(minutes: 4)));
}
