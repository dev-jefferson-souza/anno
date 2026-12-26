import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:videos/dados/catalogo.dart';
import 'package:videos/dados/catalogo_guardado.dart';
import 'package:videos/dados/categorias.dart';
import 'package:videos/dados/filtro_ano.dart';
import 'package:videos/dados/fonte_de_videos.dart';
import 'package:videos/estado/guardado.dart';
import 'package:videos/player/reprodutor.dart';
import 'package:videos/recomendar/em_alta.dart';
import 'package:videos/recomendar/ordenar.dart';
import 'package:videos/recomendar/recomendador.dart';

import 'apoio.dart';

ItemVideo v(String titulo, String canal, {int? vistas, int minutos = 3}) =>
    ItemVideo(
        id: '$titulo$canal',
        titulo: titulo,
        canal: canal,
        capa: Uri.parse('https://exemplo.test/x'),
        duracao: Duration(minutes: minutos),
        visualizacoes: vistas);

class _Eco extends CatalogoFalso {
  final termos = <String>[];

  @override
  Future<Pagina<ItemVideo>> buscar(String termo, Periodo periodo,
      {Ordem ordem = Ordem.relevancia}) async {
    termos.add(termo);
    if (falha != null) throw falha!;
    return Pagina([
      v('$termo - Sucesso (Official Video)', termo, vistas: 90000000),
      v('$termo type beat', 'Beats', vistas: 99000000),
      v('$termo mix 2017', 'Mixes', vistas: 99000000, minutos: 60),
      v('Outra coisa', 'Qualquer', vistas: 999000000),
    ]);
  }
}

class _SoJiuJitsu extends CatalogoFalso {
  @override
  Future<Pagina<ItemVideo>> buscar(String termo, Periodo periodo,
          {Ordem ordem = Ordem.relevancia}) async =>
      Pagina([
        v('Rafael Mendes | Guard Passing Options Using the Shin Trap',
            'ART OF JIU JITSU',
            vistas: 900000, minutos: 8),
        v('Gucci Gang (Official Music Video)', 'LilPumpVEVO', vistas: 100),
      ]);
}

class _Fixo extends CatalogoFalso {
  _Fixo(this.itens);
  final List<ItemVideo> itens;

  @override
  Future<Pagina<ItemVideo>> buscar(String termo, Periodo periodo,
          {Ordem ordem = Ordem.relevancia}) async =>
      Pagina(itens);
}

void main() {
  const ate = Periodo(2017);
  const so = Periodo(2017, somente: true);

  Future<Biblioteca> biblioteca() async {
    SharedPreferences.setMockInitialValues({});
    return Biblioteca(await SharedPreferences.getInstance());
  }

  test('nome da categoria leva ao gênero certo', () {
    expect(Recomendador.generoDe('trap')!.id, 'trap');
    expect(Recomendador.generoDe('Trap BR')!.id, 'rapbr');
    expect(Recomendador.generoDe('rap nacional 2017')!.id, 'rapbr');
    expect(Recomendador.generoDe('Eletrônica')!.id, 'eletronica');
    expect(Recomendador.generoDe('gameplay de terror'), isNull);
  });

  test('em 2017 o trap começa pelo XXXTENTACION, e em 2012 ele nem existe', () {
    final trap = generos.firstWhere((g) => g.id == 'trap').artistas;
    expect(Recomendador.emAltaEm(trap, ate).first.nome, 'XXXTENTACION');
    final nomes2012 = [
      for (final a in Recomendador.emAltaEm(trap, const Periodo(2012))) a.nome
    ];
    expect(nomes2012, isNot(contains('XXXTENTACION')));
    expect(nomes2012, contains('Chief Keef'));
    final so2017 = [for (final a in Recomendador.emAltaEm(trap, so)) a.nome];
    expect(so2017, isNot(contains('Chief Keef')));
  });

  test('todo gênero tem gente em todo ano de 2010 a 2020', () {
    for (final g in generos) {
      for (var ano = 2013; ano <= 2020; ano++) {
        expect(Recomendador.emAltaEm(g.artistas, Periodo(ano)), isNotEmpty,
            reason: '${g.id} $ano');
      }
    }
  });

  test('categoria trap traz XXXTENTACION e corta type beat e mix', () async {
    final eco = _Eco();
    final r = Recomendador(eco, await biblioteca());
    const trap = Categoria('minha:trap', 'trap', ['trap'], propria: true);
    final p = await r.daCategoria(trap, so, 3);
    expect(eco.termos, contains('XXXTENTACION'));
    expect(p.itens.map((x) => x.canal), contains('XXXTENTACION'));
    expect(p.itens.every((x) => x.titulo.contains('Sucesso')), isTrue);
    expect(p.itens.every((x) => x.musica), isTrue);
    final segunda = await p.proxima!();
    expect(segunda.itens, isNotEmpty);
  });

  test('o que a pessoa favorita sobe', () async {
    final b = await biblioteca();
    b.alternarFavorito(v('Nowadays', 'Lil Skies'));
    final r = Recomendador(_Eco(), b);
    final plano = r.plano(categoriasPadrao.first, so, 0);
    expect(plano.first.exige, 'Lil Skies');
    // O gênero favorito aparece mais no começo.
    final trap = {for (final a in generos.first.artistas) a.nome};
    expect(plano.take(3).every((q) => trap.contains(q.exige)), isTrue);
  });

  test('reconhece o dono mesmo com nome grudado, sem confundir', () {
    expect(fala(v('Gucci Gang', 'LilPumpVEVO'), 'Lil Pump'), isTrue);
    expect(fala(v(r'A$AP Rocky - Praise', 'x'), r'A$AP Rocky'), isTrue);
    expect(fala(v('Futures market', 'Finance'), 'Future'), isFalse);
  });

  test('clipe, áudio e letra da mesma música viram um', () {
    final notas = {
      v('Lil Skies - Nowadays ft. Landon Cube (Official Music Video)',
          'Lil Skies'): 8.0,
      v('Nowadays (Audio)', 'Lil Skies'): 7.0,
      v('Red Roses', 'Lil Skies'): 7.5,
    };
    expect(ordenar(notas).length, 2);
  });

  test('aula de jiu-jitsu com trap no título não entra', () async {
    final r = Recomendador(_SoJiuJitsu(), await biblioteca());
    const trap = Categoria('minha:trap', 'trap', ['trap'], propria: true);
    final p = await r.daCategoria(trap, so, 0);
    expect([for (final x in p.itens) x.canal], ['LilPumpVEVO']);
  });

  test('mesmo nome de música em artistas diferentes não some', () {
    expect(
        ordenar({v('Intro', 'Lil Skies'): 5.0, v('Intro', 'Migos'): 5.0})
            .length,
        2);
  });

  test('qualidade automática para em 720p, e a escolhida é respeitada', () {
    const tem = [144, 360, 720, 1080];
    expect(alturaPara(tem, 0), 720);
    expect(alturaPara(tem, 480), 360);
    expect(alturaPara(tem, 1080), 1080);
    expect(alturaPara(const [240], 144), 240);
    expect(alturaPara(const [], 0), isNull);
  });

  test('busca guardada não repete o pedido e vence depois', () async {
    SharedPreferences.setMockInitialValues({});
    var agora = DateTime(2026, 12, 25);
    final eco = _Eco();
    final g = CatalogoGuardado(eco, await SharedPreferences.getInstance(),
        agora: () => agora);
    final a = await g.buscar('Migos', so);
    final b = await g.buscar('Migos', so);
    expect(eco.termos.length, 1);
    expect(b.itens.first.visualizacoes, a.itens.first.visualizacoes);
    await g.buscar('Migos', ate);
    expect(eco.termos.length, 2);
    // Ano que já acabou vale um mês. O atual, poucos dias.
    const atual = Periodo(2026);
    await g.buscar('Migos', atual);
    agora = agora.add(const Duration(days: 5));
    await g.buscar('Migos', so);
    expect(eco.termos.length, 3);
    await g.buscar('Migos', atual);
    expect(eco.termos.length, 4);
    agora = agora.add(const Duration(days: 30));
    await g.buscar('Migos', so);
    expect(eco.termos.length, 5);
    // Se o YouTube falhar, serve o que já tinha.
    agora = agora.add(const Duration(days: 60));
    eco.falha = Exception('barrado');
    expect((await g.buscar('Migos', so)).itens, isNotEmpty);
  });

  test('não quero ver isso', () async {
    final b = await biblioteca();
    b.esconder('XXXTENTACION - Sucesso (Official Video)XXXTENTACION');
    const trap = Categoria('minha:trap', 'trap', ['trap'], propria: true);
    final p = await Recomendador(_Eco(), b).daCategoria(trap, so, 0);
    expect(p.itens.map((x) => x.canal), isNot(contains('XXXTENTACION')));
  });

  group('games', () {
    final jogos = [for (final j in jogosEmAlta) j.nome];
    test('fica só videogame', () {
      for (final x in [
        v('Joguei Minecraft por 100 Dias SEM PRESSA', 'Cocoludocolu'),
        v('Rocket League: melhores gols', 'Canal'),
        v('Os 25 Melhores Jogos Single Player NOVOS', 'gameranx'),
        v('Expedição', 'MrBeast Gaming'),
      ]) {
        expect(ehDeJogo(x, jogos), isTrue, reason: x.titulo);
      }
      for (final x in [
        v('A última pessoa restante ganha US\$ 250 mil', 'MrBeast'),
        v('Melhores Momentos: New England Patriots vs. Kansas City', 'NFL'),
        v('MELHORES MOMENTOS: BARCELONA 3 X 0 REAL SOCIEDAD', 'CazéTV'),
        v('Os melhores jogos da rodada do Brasileirão', 'Esporte'),
        v('New Santali Song 2026', 'R Music'),
      ]) {
        expect(ehDeJogo(x, jogos), isFalse, reason: x.titulo);
      }
    });

    test('todo ano tem jogos próprios para buscar', () {
      for (var ano = 2010; ano <= 2026; ano++) {
        expect(
            Recomendador.emAltaEm(jogosEmAlta, Periodo(ano, somente: true))
                .length,
            greaterThanOrEqualTo(4),
            reason: '$ano');
      }
    });
  });

  group('só do Brasil', () {
    const br = Periodo(2018, somente: true, brasil: true);

    test('música vem só dos gêneros daqui', () async {
      final r = Recomendador(_Eco(), await biblioteca());
      final nomes = [
        for (final q in r.plano(categoriasPadrao.first, br, 0))
          if (q.exige != null) q.exige
      ];
      expect(nomes, contains('Matuê'));
      expect(nomes, isNot(contains('XXXTENTACION')));
    });

    test('pergunta o país de quem não conhece e tira quem é de fora', () async {
      ItemVideo de(String id, String titulo, String canal) => ItemVideo(
          id: id,
          titulo: titulo,
          canal: canal,
          canalId: 'canal$id',
          capa: Uri.parse('https://exemplo.test/x'));
      final c = _Fixo([
        de('1', 'Minecraft: A CASA', 'AuthenticGames'),
        de('2', 'Sobrevivi 100 dias no Minecraft', 'Gringo'),
        de('3', 'Minecraft hardcore', 'Mineiro'),
      ])
        ..paises = {'canal2': 'Estados Unidos', 'canal3': 'Brasil'};
      final r = Recomendador(c, await biblioteca());
      final p = await r.daCategoria(categoriasPadrao[1], br, 0);
      expect({for (final x in p.itens) x.id}, {'1', '3'});
      expect(c.paisesPedidos, isNot(contains('canal1')));
    });

    test('o país fica guardado', () async {
      final c = _Eco()..paises = {'x': 'Brasil'};
      await biblioteca();
      final g = CatalogoGuardado(c, await SharedPreferences.getInstance());
      expect(await g.paisDoCanal('x'), 'Brasil');
      expect(await g.paisDoCanal('x'), 'Brasil');
      expect(c.paisesPedidos, ['x']);
    });

    test('sem o filtro, não pergunta nada', () async {
      final c = _Eco();
      final r = Recomendador(c, await biblioteca());
      await r.daCategoria(categoriasPadrao[1], so, 0);
      expect(c.paisesPedidos, isEmpty);
    });
  });
}
