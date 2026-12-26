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
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    final catalogo = CatalogoYoutube();
    final r = Recomendador(catalogo,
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
    try {
      final achado = await catalogo.buscar(
          'xxxtentacion jocelyn flores', const Periodo(2017));
      final video = achado.itens.first;
      for (final p in [const Periodo(2017), const Periodo(2017, somente: true)]) {
        final c = await catalogo.comentarios(video, p);
        // ignore: avoid_print
        print('AMOSTRA comentários de ${video.titulo}, ${p.rotulo}: '
            '${c.itens.length}, tem mais: ${c.proxima != null}');
        for (final x in c.itens.take(4)) {
          // ignore: avoid_print
          print('AMOSTRA   ${x.quando} | ${x.texto.split('\n').first}');
        }
      }
      final iguais = await r.parecidos(video, const Periodo(2017));
      // ignore: avoid_print
      print('AMOSTRA == Parecidos com ${video.titulo}');
      for (final v in iguais.take(12)) {
        // ignore: avoid_print
        print('AMOSTRA ${v.visualizacoes} | ${v.dataTexto} | ${v.canal} | '
            '${v.titulo}');
      }
    } catch (e, s) {
      // ignore: avoid_print
      print('AMOSTRA falhou: $e ${'$s'.split('\n').take(4).join(' / ')}');
    }
  }, timeout: const Timeout(Duration(minutes: 4)));
}
