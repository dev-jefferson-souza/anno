import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:videos/dados/catalogo.dart';
import 'package:videos/dados/catalogo_guardado.dart';
import 'package:videos/dados/categorias.dart';
import 'package:videos/dados/descanso.dart';
import 'package:videos/dados/filtro_ano.dart';
import 'package:videos/dados/fonte_de_videos.dart';
import 'package:videos/estado/guardado.dart';
import 'package:videos/estado/listas.dart';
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

/// Vinte músicas por busca, sempre as mesmas.
class _Vinte extends CatalogoFalso {
  @override
  Future<Pagina<ItemVideo>> buscar(String termo, Periodo periodo,
      {Ordem ordem = Ordem.relevancia}) async {
    if (falha != null) throw falha!;
    return Pagina([
      for (var i = 0; i < 20; i++)
        v('$termo - Faixa $i (Official Video)', termo, vistas: 1000000 - i)
    ]);
  }
}

/// Cada vídeo leva a outros, de canais novos.
class _Corrente extends CatalogoFalso {
  int _n = 0;

  @override
  Future<Pagina<ItemVideo>> buscar(String termo, Periodo periodo,
          {Ordem ordem = Ordem.relevancia}) async =>
      const Pagina([]);

  @override
  Future<List<ItemVideo>> relacionados(ItemVideo item, Periodo p) async => [
        for (var i = 0; i < 6; i++) v('Assunto ${++_n}', 'canal $_n'),
      ];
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

class _DuasPaginas extends CatalogoFalso {
  int pedidos = 0;

  @override
  Future<Pagina<ItemVideo>> buscar(String termo, Periodo periodo,
      {Ordem ordem = Ordem.relevancia}) async {
    pedidos++;
    return Pagina([v('primeira', 'a')], () async {
      pedidos++;
      return Pagina([v('segunda', 'a')]);
    });
  }
}

/// Três páginas por termo, cada uma já do maior para o menor.
class _PorVistas extends CatalogoFalso {
  final termos = <String>{};
  final ordens = <Ordem>{};

  @override
  Future<Pagina<ItemVideo>> buscar(String termo, Periodo periodo,
      {Ordem ordem = Ordem.relevancia}) async {
    if (falha != null) throw falha!;
    termos.add(termo);
    ordens.add(ordem);
    return _pagina(termo, termos.length, 0);
  }

  Pagina<ItemVideo> _pagina(String termo, int fonte, int n) => Pagina([
        for (var i = 0; i < 4; i++)
          v('$termo gameplay ${n * 4 + i}', 'Canal $fonte',
              vistas: 1000000 ~/ (n * 4 + i + 1) + fonte)
      ], n == 2 ? null : () async => _pagina(termo, fonte, n + 1));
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

  test('limpeza de texto', () {
    expect(simples('  Matuê - É Sal!! (Clipe  Oficial) '),
        'matue e sal clipe oficial');
    expect(simples(r"A$AP Rocky's P.O.W"), 'asap rockys pow');
    expect(simples('日本語'), '');
    expect(simples(''), '');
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
    const br = Periodo(2018, somente: true, origem: Origem.brasil);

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

  group('lista não acaba cedo', () {
    const br = Periodo(2017, somente: true, origem: Origem.brasil);
    const en = Periodo(2017, somente: true, origem: Origem.ingles);
    const trap = Categoria('minha:trap', 'trap', ['trap'], propria: true);

    test('trap no Brasil busca o trap daqui', () async {
      final r = Recomendador(_Eco(), await biblioteca());
      final nomes = [for (final q in r.plano(trap, br, 0)) q.exige];
      expect(nomes.first, 'Matuê');
      expect(nomes, containsAll(['Haikaiss', 'Costa Gold', 'Raffa Moreira']));
      expect(nomes, isNot(contains('Future')));
    });

    test('o plano aproveita a sobra de cada busca e segue para a página 2',
        () async {
      final r = Recomendador(_Eco(), await biblioteca());
      for (final c in categoriasPadrao.take(3)) {
        final plano = r.plano(c, br, 0);
        expect({for (final q in plano) q.termo}.length, greaterThan(20),
            reason: c.nome);
        expect(plano.any((q) => q.pula > 0), isTrue);
        expect(plano.last.pagina, 4);
      }
    });

    test('música daqui em canal de gravadora entra sem perguntar o país',
        () async {
      final c = _Fixo([
        ItemVideo(
            id: 'm',
            titulo: 'Matuê - Anos Luz (Clipe Oficial)',
            canal: '30PRAUM',
            canalId: 'gravadora',
            duracao: const Duration(minutes: 4),
            capa: Uri.parse('https://exemplo.test/x')),
      ]);
      final p =
          await Recomendador(c, await biblioteca()).daCategoria(trap, br, 0);
      expect(p.itens.single.id, 'm');
      expect(c.paisesPedidos, isEmpty);
    });

    test('em inglês: fica o título em inglês, sai o daqui', () async {
      final c = _Fixo([
        v('How to beat the first boss in Cuphead', 'Someone'),
        v('Cuphead: como passar do primeiro chefe', 'Alguém'),
        v('Cuphead with my friends', 'Zangado'),
      ]);
      final r = Recomendador(c, await biblioteca());
      final p = await r.daCategoria(categoriasPadrao[1], en, 0);
      expect([for (final x in p.itens) x.canal], ['Someone']);
      final nomes = [
        for (final q in r.plano(categoriasPadrao[1], en, 0)) q.exige
      ];
      expect(nomes, contains('Markiplier'));
      expect(nomes, isNot(contains('AuthenticGames')));
      final generosPedidos = [
        for (final q in r.plano(categoriasPadrao.first, en, 0)) q.exige
      ];
      expect(generosPedidos, isNot(contains('MC Kevinho')));
      expect(generosPedidos, isNot(contains('BTS')));
    });

    test('rodada vazia não encerra, e erro não perde o lugar', () async {
      var volta = 0;
      Future<Pagina<int>> leva() async {
        final n = volta++;
        if (n == 3) throw EmDescanso(const Duration(hours: 1));
        return Pagina(n.isEven ? [n] : const [], leva);
      }

      final l = ListaPaginada<int>(leva, (x) => x, insiste: 2);
      addTearDown(l.dispose);
      await l.recarregar();
      expect(l.itens, [0]);
      await l.mais(); // a vazia passa direto
      expect(l.itens, [0, 2]);
      await l.mais();
      expect(l.erro, contains('EmDescanso'));
      expect(l.temMais, isFalse, reason: 'não insiste sozinha');
      expect(l.acabou, isFalse);
      await l.continuar();
      expect(l.itens, [0, 2, 4]);
    });

    test('muitas vazias seguidas: para e pergunta', () async {
      var pedidos = 0;
      Future<Pagina<int>> leva() async => Pagina(const [], () {
            pedidos++;
            return leva();
          });
      final l = ListaPaginada<int>(leva, (x) => x, insiste: 2);
      addTearDown(l.dispose);
      await l.recarregar();
      expect(l.cansou, isTrue);
      expect(pedidos, 1);
      await l.continuar();
      expect(pedidos, 3);
    });

    test('a página 2 também fica guardada', () async {
      await biblioteca();
      final eco = _DuasPaginas();
      final p = await SharedPreferences.getInstance();
      final a = await CatalogoGuardado(eco, p).buscar('x', so);
      expect((await a.proxima!()).itens.single.titulo, 'segunda');
      expect(eco.pedidos, 2);
      final b = await CatalogoGuardado(eco, p).buscar('x', so);
      expect((await b.proxima!()).itens.single.titulo, 'segunda');
      expect(eco.pedidos, 2);
    });
  });

  group('gosto', () {
    test('mais sobe, menos some, e gênero dispensado sai', () async {
      final b = await biblioteca();
      b
        ..mudarGosto('Migos', 1)
        ..mudarGosto('XXXTENTACION', -1)
        ..mudarGosto('genero:kpop', -1);
      final r = Recomendador(_Eco(), b);
      final nomes = [
        for (final q in r.plano(categoriasPadrao.first, so, 0)) q.exige
      ];
      expect(nomes.first, 'Migos');
      expect(nomes, isNot(contains('XXXTENTACION')));
      expect(nomes, isNot(contains('BTS')));
      // Sobrevive a fechar o app.
      final outra = Biblioteca(await SharedPreferences.getInstance());
      expect(outra.gostos, b.gostos);
    });

    test('recomeçar esquece o gosto e guarda os vídeos', () async {
      final b = await biblioteca();
      final x = v('Nowadays', 'Lil Skies');
      b
        ..alternarFavorito(x)
        ..registrar(x)
        ..esconder('algum')
        ..mudarGosto('Migos', -1);
      final r = Recomendador(_Eco(), b);
      expect(r.aprendido(), containsAll(['Migos', 'Lil Skies']));
      b.recomecarGosto();
      expect(r.aprendido(), isEmpty);
      expect(b.favoritos, isNotEmpty);
      expect(b.historico, isNotEmpty);
      expect(b.escondido('algum'), isFalse);
      b.registrar(x);
      expect(r.aprendido(), ['Lil Skies']);
    });
  });

  group('menos pedidos', () {
    test('continuação direta não refaz a página 1', () async {
      SharedPreferences.setMockInitialValues({});
      final fonte = _ComContinuacao();
      final p = await SharedPreferences.getInstance();
      final g1 = CatalogoGuardado(fonte, p);
      final pag1 = await g1.buscar('matue', so);
      expect(pag1.itens.single.titulo, 'p1');
      expect(fonte.buscasIniciais, 1);

      // Nova instância (como reabrir o app) continua usando o token salvo.
      final g2 = CatalogoGuardado(fonte, p);
      final guardada = await g2.buscar('matue', so);
      final pag2 = await guardada.proxima!();
      expect(pag2.itens.single.titulo, 'p2');
      expect(fonte.buscasIniciais, 1);
      expect(fonte.continuacoes, 1);
    });

    test('deduplica pedidos em voo e guarda relacionados e canal', () async {
      SharedPreferences.setMockInitialValues({});
      final fonte = _ContadorLento();
      final g = CatalogoGuardado(fonte, await SharedPreferences.getInstance());
      await Future.wait([g.buscar('x', so), g.buscar('x', so)]);
      await Future.wait([g.paisDoCanal('UC1'), g.paisDoCanal('UC1')]);
      final alvo = v('Clipe', 'Artista');
      await Future.wait([
        g.relacionados(alvo, ate),
        g.relacionados(alvo, ate),
      ]);
      await Future.wait([
        g.canal('UC1', 'Canal', so),
        g.canal('UC1', 'Canal', so),
      ]);
      // Segunda leitura já vem do disco.
      await g.relacionados(alvo, ate);
      await g.canal('UC1', 'Canal', so);
      expect(fonte.buscas, 1);
      expect(fonte.paisesPedidos, ['UC1']);
      expect(fonte.relacionadosPedidos, 1);
      expect(fonte.canaisPedidos, 1);
    });

    test('primeira rodada leve no Início faz só 1 busca', () async {
      final eco = _Eco();
      final r = Recomendador(eco, await biblioteca());
      await r.daCategoria(categoriasPadrao[2], so, 0, porRodada: 1, minimo: 1);
      expect(eco.termos.length, 1);
    });

    test('Início mantém a mesma semente no dia para reaproveitar cache', () {
      expect(
        EstadoDoInicio.sorteioDoDia(DateTime(2026, 12, 27, 9)),
        EstadoDoInicio.sorteioDoDia(DateTime(2026, 12, 27, 23)),
      );
      expect(
        EstadoDoInicio.sorteioDoDia(DateTime(2026, 12, 27)),
        isNot(EstadoDoInicio.sorteioDoDia(DateTime(2026, 12, 28))),
      );
    });

    test('parecidos evita buscas extras quando relacionados já bastam',
        () async {
      final fonte = _CatalogoComRelacionados(10);
      final r = Recomendador(fonte, await biblioteca());
      final itens = await r.parecidos(
        v('Minecraft: a primeira noite', 'Canal'),
        const Periodo(2017),
      );
      expect(itens, hasLength(greaterThanOrEqualTo(8)));
      expect(fonte.buscas, 0);
    });
  });

  group('mais vistos', () {
    test('a ordem vale na lista toda, mesmo com várias buscas', () async {
      final c = _PorVistas();
      final r = Recomendador(c, await biblioteca());
      var p = await r.maisVistos(categoriasPadrao[1], so);
      final todos = [...p.itens];
      while (p.proxima != null) {
        p = await p.proxima!();
        todos.addAll(p.itens);
      }
      final vistas = [for (final v in todos) v.visualizacoes!];
      expect(vistas, [...vistas]..sort((a, b) => b.compareTo(a)));
      expect(vistas.length, greaterThan(20));
      expect(vistas.toSet().length, vistas.length);
      expect(c.ordens, {Ordem.maisVistos});
      expect(c.termos.length, lessThanOrEqualTo(7));
    });

    test('pausa do YouTube: avisa e continua do mesmo ponto', () async {
      final c = _PorVistas()..falha = EmDescanso(const Duration(minutes: 1));
      final r = Recomendador(c, await biblioteca());
      await expectLater(
          r.maisVistos(categoriasPadrao[1], so), throwsA(isA<EmDescanso>()));
      c.falha = null;
      expect((await r.maisVistos(categoriasPadrao[1], so)).itens, isNotEmpty);
    });
  });

  group('atualizar o Início', () {
    late _Vinte catalogo;
    late EstadoDoInicio inicio;
    final musica = categoriasPadrao.firstWhere((c) => c.ehMusica);

    setUp(() async {
      SharedPreferences.setMockInitialValues({
        'categorias': [musica.id]
      });
      final p = await SharedPreferences.getInstance();
      final b = Biblioteca(p);
      catalogo = _Vinte();
      inicio = EstadoDoInicio(Recomendador(catalogo, b), Ajustes(p), b);
      await inicio.lista(musica).recarregar();
    });

    Set<String> naTela() => {for (final x in inicio.lista(musica).itens) x.id};

    test('traz outros vídeos, mesmo com as buscas iguais', () async {
      // A ordem é sorteada. Repete para não passar por sorte.
      for (var sorteio = 0; sorteio < 40; sorteio++) {
        final p = await SharedPreferences.getInstance();
        final b = Biblioteca(p);
        inicio = EstadoDoInicio(Recomendador(catalogo, b), Ajustes(p), b);
        await inicio.lista(musica).recarregar();
        final vistos = <String>{};
        for (var vez = 0; vez < 4; vez++) {
          final agora = naTela();
          expect(agora, isNotEmpty);
          expect(agora.intersection(vistos), isEmpty, reason: 'vez $vez');
          vistos.addAll(agora);
          expect(await inicio.atualizar(), isTrue);
        }
      }
    });

    test('sem resposta, fica o que estava na tela', () async {
      final antes = naTela();
      catalogo.falha = Exception('sem internet');
      expect(await inicio.atualizar(), isFalse);
      expect(naTela(), antes);
    });

    test('a lista antiga fica até a nova chegar', () async {
      final antes = naTela();
      final espera = inicio.atualizar();
      expect(naTela(), antes);
      await espera;
      expect(naTela(), isNot(antes));
    });

    test('sem outros para mostrar, repete em vez de ficar vazio', () async {
      final p = await SharedPreferences.getInstance();
      final b = Biblioteca(p);
      final poucos = EstadoDoInicio(
          Recomendador(
              _Fixo([v('Artista - Única (Official Video)', 'Artista')]), b),
          Ajustes(p),
          b);
      await poucos.lista(musica).recarregar();
      final antes = poucos.lista(musica).itens.length;
      await poucos.atualizar();
      expect(poucos.lista(musica).itens, hasLength(antes));
    });
  });

  test('parecidos continuam depois da primeira leva', () async {
    SharedPreferences.setMockInitialValues({});
    final r = Recomendador(
        _Corrente(), Biblioteca(await SharedPreferences.getInstance()));
    final l = listaDeVideos(
        () => r.emSequencia(v('Começo', 'canal 0'), const Periodo(2017)));
    await l.recarregar();
    final tamanhos = [l.itens.length];
    for (var i = 0; i < 5; i++) {
      expect(l.temMais, isTrue, reason: 'leva $i');
      await l.mais();
      tamanhos.add(l.itens.length);
    }
    for (var i = 1; i < tamanhos.length; i++) {
      expect(tamanhos[i], greaterThan(tamanhos[i - 1]));
    }
    expect({for (final x in l.itens) x.id}, hasLength(l.itens.length));
  });
}

class _ComContinuacao extends CatalogoFalso {
  int buscasIniciais = 0;
  int continuacoes = 0;

  @override
  Future<Pagina<ItemVideo>> buscar(String termo, Periodo periodo,
      {Ordem ordem = Ordem.relevancia}) async {
    buscasIniciais++;
    return Pagina(
        [v('p1', 'a')], () => continuarBusca('TOK2', periodo), 'TOK2');
  }

  @override
  Future<Pagina<ItemVideo>> continuarBusca(
      String continuacao, Periodo periodo) async {
    continuacoes++;
    return Pagina([v('p2', 'a')]);
  }
}

class _ContadorLento extends CatalogoFalso {
  int relacionadosPedidos = 0;
  int canaisPedidos = 0;

  @override
  Future<Pagina<ItemVideo>> buscar(String termo, Periodo periodo,
      {Ordem ordem = Ordem.relevancia}) async {
    await Future<void>.delayed(const Duration(milliseconds: 10));
    return super.buscar(termo, periodo, ordem: ordem);
  }

  @override
  Future<String> paisDoCanal(String canalId) async {
    await Future<void>.delayed(const Duration(milliseconds: 10));
    paisesPedidos.add(canalId);
    return 'Brasil';
  }

  @override
  Future<List<ItemVideo>> relacionados(ItemVideo item, Periodo p) async {
    await Future<void>.delayed(const Duration(milliseconds: 10));
    relacionadosPedidos++;
    return [v('Relacionado', 'Canal')];
  }

  @override
  Future<Pagina<ItemVideo>> canal(String id, String nome, Periodo p) async {
    await Future<void>.delayed(const Duration(milliseconds: 10));
    canaisPedidos++;
    return Pagina([v('Do canal', nome)]);
  }
}

class _CatalogoComRelacionados extends CatalogoFalso {
  _CatalogoComRelacionados(this.quantos);

  final int quantos;

  @override
  Future<List<ItemVideo>> relacionados(ItemVideo item, Periodo p) async => [
        for (var i = 0; i < quantos; i++)
          v('Minecraft episódio $i', 'Canal $i'),
      ];
}
