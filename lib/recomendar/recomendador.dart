import 'dart:math';

import '../dados/catalogo.dart';
import '../dados/categorias.dart';
import '../dados/descanso.dart';
import '../dados/filtro_ano.dart';
import '../dados/fonte_de_videos.dart';
import '../dados/textos.dart';
import '../diagnostico.dart';
import '../estado/guardado.dart';
import 'em_alta.dart';
import 'ordenar.dart';

/// Uma busca que o recomendador vai fazer.
class Consulta {
  const Consulta(this.termo,
      {this.exige,
      this.musica = false,
      this.ordem = Ordem.relevancia,
      this.reforco = 0,
      this.garantida = false,
      this.deQuem = false,
      this.pula = 0,
      this.leva = 4,
      this.pagina = 1});

  final String termo;

  /// Nome que precisa aparecer no título ou no canal.
  final String? exige;
  final bool musica;
  final Ordem ordem;
  final double reforco;

  /// O nome exigido já diz que é da categoria, como um canal de jogos.
  final bool garantida;

  /// O nome exigido é de uma pessoa ou canal, então já diz de onde é.
  final bool deQuem;

  /// Que pedaço do resultado usar. Voltar para pegar o resto não gasta
  /// pedido: a busca está guardada.
  final int pula;
  final int leva;
  final int pagina;

  Consulta pedaco(
          {required int pula, required int leva, int? pagina, Ordem? ordem}) =>
      Consulta(termo,
          exige: exige,
          musica: musica,
          ordem: ordem ?? this.ordem,
          reforco: reforco,
          garantida: garantida,
          deQuem: deQuem,
          pula: pula,
          leva: leva,
          pagina: pagina ?? this.pagina);
}

/// Uma busca por visualizações, com o que já chegou e ainda não saiu.
class _FonteOrdenada {
  _FonteOrdenada(this.q);

  final Consulta q;
  List<ItemVideo> espera = [];
  Future<Pagina<ItemVideo>> Function()? proxima;
  bool acabou = false;
}

/// Decide o que mostrar. Não conhece o YouTube, só o [Catalogo].
class Recomendador {
  Recomendador(this._catalogo, this._biblioteca, {Random? sorte})
      : _sorte = sorte ?? Random();

  final Catalogo _catalogo;
  final Biblioteca _biblioteca;
  final Random _sorte;

  /// O que já apareceu no Início desde que o app abriu.
  final _mostrados = <String>{};

  /// Ao atualizar, estes vão para o fim das próximas levas. Não somem: se não
  /// houver outros, voltam a aparecer.
  void jaMostrados(Iterable<String> ids) {
    for (final id in ids) {
      _mostrados
        ..remove(id)
        ..add(id);
    }
    while (_mostrados.length > 400) {
      _mostrados.remove(_mostrados.first);
    }
  }

  /// Maior que qualquer diferença de nota.
  double _repetido(ItemVideo v) => _mostrados.contains(v.id) ? -100 : 0;

  static const _porRodada = 3;

  /// Uma leva só volta com menos que isto depois de tentar algumas rodadas.
  static const _minimo = 5;
  static const _rodadasPorLeva = 3;

  /// Quem estava em alta no período, do mais forte para o mais fraco.
  static List<EmAlta> emAltaEm(List<EmAlta> todos, Periodo p) {
    final noAuge = [
      for (final e in todos)
        if (e.de <= p.ano && e.ate >= p.ano) e
    ];
    if (p.somente) return noAuge;
    final passados = [
      for (final e in todos)
        if (e.ate < p.ano) e
    ]..sort((a, b) => b.ate.compareTo(a.ate));
    return [...noAuge, ...passados];
  }

  /// "trap", "Trap br", "rap nacional 2017"... Vence o apelido mais longo.
  static Genero? generoDe(String nome) {
    final n = ' ${simples(nome)} ';
    Genero? achado;
    var tamanho = 0;
    for (final g in generos) {
      for (final a in g.apelidos.map(simples)) {
        if (a.length > tamanho && n.contains(' $a ')) {
          achado = g;
          tamanho = a.length;
        }
      }
    }
    return achado;
  }

  /// Quanto a pessoa gosta de cada nome conhecido. Favorito pesa mais.
  Map<String, double> _gosto() {
    final pesos = <String, double>{};
    void somar(Iterable<ItemVideo> itens, double peso) {
      for (final v in itens) {
        for (final g in generos) {
          for (final a in g.artistas) {
            if (_biblioteca.pesaNoGosto(v.id) && fala(v, a.nome)) {
              pesos.update(a.nome, (x) => x + peso, ifAbsent: () => peso);
            }
          }
        }
      }
    }

    somar(_biblioteca.favoritos.take(60), 3);
    somar(_biblioteca.historico.take(60), 1);
    _biblioteca.gostos.forEach((nome, valor) {
      if (valor > 0) {
        pesos.update(nome, (x) => x + 8, ifAbsent: () => 8);
      } else {
        pesos.remove(nome);
      }
    });
    return pesos;
  }

  /// Quem a pessoa pediu para ver menos.
  bool _dispensado(ItemVideo v) => _biblioteca.gostos.entries.any(
      (g) => g.value < 0 && !g.key.startsWith('genero:') && fala(v, g.key));

  double _querMais(ItemVideo v) => _biblioteca.gostos.entries.any(
          (g) => g.value > 0 && !g.key.startsWith('genero:') && fala(v, g.key))
      ? .8
      : 0;

  /// O artista conhecido de [v] ou, se não houver, o canal.
  static String quemFez(ItemVideo v) {
    for (final g in generos) {
      for (final a in g.artistas) {
        if (fala(v, a.nome)) return a.nome;
      }
    }
    return v.canal;
  }

  /// O que o app entendeu do gosto, do mais forte ao mais fraco.
  List<String> aprendido() {
    final pesos = _gosto()..removeWhere((n, _) => n.startsWith('genero:'));
    for (final v in [
      ..._biblioteca.historico.take(60),
      ..._biblioteca.favoritos.take(60),
    ]) {
      if (!_biblioteca.pesaNoGosto(v.id)) continue;
      final nome = quemFez(v);
      if (nome == v.canal && nome.isNotEmpty) {
        pesos.update(nome, (x) => x + 1, ifAbsent: () => 1);
      }
    }
    final ditos = [
      for (final n in _biblioteca.gostos.keys)
        if (!n.startsWith('genero:')) n
    ];
    final ordem = pesos.keys.where((n) => !ditos.contains(n)).toList()
      ..sort((a, b) => pesos[b]!.compareTo(pesos[a]!));
    return [...ditos, ...ordem.take(18)];
  }

  List<Genero> _generosPorGosto(Map<String, double> gosto) {
    double peso(Genero g) => g.artistas.fold(
        _biblioteca.gostoDe('genero:${g.id}') * 50,
        (s, a) => s + (gosto[a.nome] ?? 0));
    final ordem = {for (final (i, g) in generos.indexed) g: i};
    return [...generos]..sort((a, b) {
        final d = peso(b).compareTo(peso(a));
        return d != 0 ? d : ordem[a]!.compareTo(ordem[b]!);
      });
  }

  Consulta _doArtista(EmAlta a, Map<String, double> gosto) => Consulta(
        a.busca == null ? a.nome : '${a.nome} ${a.busca}',
        exige: a.nome,
        musica: true,
        deQuem: true,
        reforco: min(gosto[a.nome] ?? 0, 5) * .15,
      );

  /// O plano de buscas de uma categoria, do mais importante ao resto.
  ///
  /// [variar] troca a ordem entre vizinhos. Quem é mais importante continua
  /// no começo, mas não é sempre o mesmo nome que abre a lista.
  List<Consulta> plano(Categoria c, Periodo p, int sorteio,
      {bool variar = false}) {
    final base = [
      for (final q in _base(c, p, sorteio))
        if (q.exige == null || _biblioteca.gostoDe(q.exige!) >= 0) q
    ];
    if (!variar) return _aprofundar(base);
    final sorte = Random(sorteio);
    return _aprofundar([
      for (var i = 0; i < base.length; i += 6)
        ...base.skip(i).take(6).toList()..shuffle(sorte),
    ]);
  }

  /// Depois de cada bloco de buscas novas, usa o que sobrou delas. No fim,
  /// vai para as páginas seguintes.
  static List<Consulta> _aprofundar(List<Consulta> base) {
    const bloco = 6;
    int leva(Consulta q) => q.exige == null ? 12 : 4;
    final saida = <Consulta>[];
    for (var i = 0; i < base.length; i += bloco) {
      final parte = [
        for (final q in base.skip(i).take(bloco))
          q.pedaco(pula: 0, leva: leva(q))
      ];
      saida
        ..addAll(parte)
        ..addAll([for (final q in parte) q.pedaco(pula: q.leva, leva: 30)]);
    }
    return [
      ...saida,
      for (var pagina = 2; pagina <= 4; pagina++)
        for (final q in base) q.pedaco(pula: 0, leva: 30, pagina: pagina),
    ];
  }

  List<Consulta> _base(Categoria c, Periodo p, int sorteio) {
    final gosto = _gosto();
    final termos = p.ingles ? termosEmIngles[c.id] ?? c.termos : c.termos;
    final geral = [
      for (var i = 0; i < termos.length; i++)
        Consulta(
            termos[(sorteio + i) % termos.length]
                .replaceAll('{ano}', '${p.ano}'),
            musica: c.ehMusica),
    ];

    final pedido = c.propria ? generoDe(c.nome) : null;
    if (pedido != null) {
      final genero = _generoNaOrigem(pedido, p);
      final artistas = emAltaEm(genero.artistas, p);
      final trap = pedido.id == 'trap' && genero.id != 'trap';
      return [
        for (final a in _comGostoNaFrente([
          // "Trap" no Brasil começa por quem é do trap, e depois abre.
          if (trap) ...artistas.where((a) => trapDoBrasil.contains(a.nome)),
          for (final a in artistas)
            if (!trap || !trapDoBrasil.contains(a.nome)) a,
        ], gosto))
          _doArtista(a, gosto),
        Consulta('${c.nome} ${p.ano}', musica: true),
        if (p.brasil)
          Consulta('${c.nome} brasileiro clipe oficial', musica: true),
        if (!p.brasil) Consulta('${c.nome} official video', musica: true),
      ];
    }
    if (c.ehMusica) {
      final ordem = [
        for (final g in _generosPorGosto(gosto))
          if (_generoCabe(g, p)) g
      ];
      final temGosto = gosto.isNotEmpty ||
          _biblioteca.gostos.keys.any((n) => n.startsWith('genero:'));
      final filas = [
        for (final (i, g) in ordem.indexed)
          (
            _comGostoNaFrente(emAltaEm(g.artistas, p), gosto),
            // O gênero preferido aparece mais.
            temGosto && i == 0 ? 3 : 1,
          ),
      ];
      final vistos = <String>{};
      final saida = <Consulta>[];
      for (var volta = 0; volta < 8; volta++) {
        for (final (fila, vezes) in filas) {
          for (final a in fila.skip(volta * vezes).take(vezes)) {
            if (vistos.add(a.nome)) saida.add(_doArtista(a, gosto));
          }
        }
      }
      // Uma busca aberta logo cedo, caso os nomes rendam pouco no período.
      return [
        ...saida.take(4),
        ...geral.take(1),
        ...saida.skip(4),
        ...geral.skip(1),
      ];
    }

    final ehJogo = c.id == 'games';
    final ehTela = c.id == 'filmes';
    // Canais: o nome já diz a categoria e de onde é.
    final canais = switch (p.origem) {
      Origem.brasil => [
          if (ehJogo) ...gamersDoBrasil,
          for (final e in canaisEmAlta[c.id] ?? const <EmAlta>[])
            if (nomesDoBrasil.contains(e.nome)) e,
          ...?canaisDoBrasil[c.id],
        ],
      Origem.ingles => [
          for (final e in canaisEmAlta[c.id] ?? const <EmAlta>[])
            if (!nomesDoBrasil.contains(e.nome)) e,
          ...?canaisEmIngles[c.id],
        ],
      Origem.todas => canaisEmAlta[c.id] ?? const <EmAlta>[],
    };
    // Obras: jogo, filme ou série. Qualquer canal pode falar delas.
    final obras = ehJogo
        ? jogosEmAlta
        : ehTela
            ? telasEmAlta
            : const <EmAlta>[];
    final extra = switch ((ehJogo, p.origem)) {
      (true, Origem.brasil) => ' gameplay português',
      (true, _) => ' gameplay',
      (_, Origem.brasil) => ' trailer dublado',
      _ => ' trailer',
    };
    final daVez = Random(sorteio);
    final a = _comGostoNaFrente(_variar(emAltaEm(canais, p), daVez), gosto);
    final b = _variar(emAltaEm(obras, p), daVez).take(24).toList();
    if (a.isEmpty && b.isEmpty) {
      return [
        ...geral,
        for (final g in geral) Consulta(g.termo, ordem: Ordem.maisVistos),
        if (c.propria) ...[
          Consulta('${c.nome} ${p.ano}'),
          if (p.brasil) Consulta('${c.nome} português'),
        ],
      ];
    }
    final saida = <Consulta>[];
    for (var i = 0; i < max(a.length, b.length); i++) {
      if (i < a.length) {
        final e = a[i];
        saida.add(Consulta(e.busca == null ? e.nome : '${e.nome} ${e.busca}',
            exige: e.nome, garantida: true, deQuem: true));
      }
      if (i < b.length) {
        final e = b[i];
        saida.add(Consulta(
            e.busca == null ? '${e.nome}$extra' : '${e.nome} ${e.busca}',
            exige: e.nome));
      }
      // Um pouco de busca aberta no meio, para não ser só nome conhecido.
      if (i.isOdd && i ~/ 2 < geral.length) saida.add(geral[i ~/ 2]);
    }
    return [...saida, ...geral.skip(max(a.length, b.length) ~/ 2)];
  }

  /// Os quatro mais fortes ficam; o resto varia a cada abertura.
  static List<EmAlta> _variar(List<EmAlta> l, Random sorte) =>
      [...l.take(4), ...l.skip(4).toList()..shuffle(sorte)];

  static Genero _generoNaOrigem(Genero g, Periodo p) {
    final daqui = p.brasil ? generoNoBrasil[g.id] : null;
    return daqui == null ? g : generos.firstWhere((x) => x.id == daqui);
  }

  bool _generoCabe(Genero g, Periodo p) =>
      _biblioteca.gostoDe('genero:${g.id}') >= 0 &&
      switch (p.origem) {
        Origem.todas => true,
        Origem.brasil => generosDoBrasil.contains(g.id),
        Origem.ingles => !generosDoBrasil.contains(g.id) &&
            !generosEmOutraLingua.contains(g.id),
      };

  static final _jogos = [for (final j in jogosEmAlta) j.nome];

  /// Artistas daqui. Muita música sai no canal da gravadora, então o nome no
  /// título já vale.
  static final _artistasDaqui = [
    for (final g in generos)
      if (generosDoBrasil.contains(g.id))
        for (final a in g.artistas) a.nome,
  ];

  static final _canaisDaqui = {
    for (final n in [
      ...nomesDoBrasil,
      for (final g in gamersDoBrasil) g.nome,
      for (final l in canaisDoBrasil.values)
        for (final e in l) e.nome,
    ])
      simples(n).replaceAll(' ', ''),
  };

  static bool _conhecidoDaqui(ItemVideo v) {
    final canal = simples(v.canal)
        .replaceAll(RegExp(r' ?(vevo|topic|oficial)$'), '')
        .replaceAll(' ', '');
    return _canaisDaqui.contains(canal) ||
        (pareceMusica(v) && _artistasDaqui.any((a) => fala(v, a)));
  }

  static const _paisesDoIngles = {
    'Estados Unidos', 'Reino Unido', 'Canadá', 'Austrália', 'Irlanda', //
    'Nova Zelândia',
  };

  /// Deixa só o que é da origem escolhida. [certos] já se sabe que são.
  ///
  /// O título é uma pista fraca, porque o YouTube traduz os de fora. Na
  /// dúvida, pergunta o país do canal. Isso custa pedidos, então só quando
  /// falta vídeo, e para poucos canais por vez.
  Future<List<ItemVideo>> _daOrigem(List<ItemVideo> itens, Periodo p,
      {Set<String> certos = const {}}) async {
    if (p.origem == Origem.todas) return itens;
    final sim = <String>{};
    final duvida = <ItemVideo>[];
    for (final v in itens) {
      final idioma = idiomaDe(v.titulo);
      if (certos.contains(v.id)) {
        sim.add(v.id);
      } else if (_conhecidoDaqui(v)) {
        if (p.brasil) sim.add(v.id);
      } else if (p.ingles && idioma == 'en') {
        sim.add(v.id);
      } else if (!(p.brasil && idioma == 'en') && v.canalId != null) {
        duvida.add(v);
      }
    }
    Object? falha;
    if (sim.length < _minimo) {
      final canais = {for (final v in duvida) v.canalId!}.take(2);
      await Future.wait(canais.map((id) async {
        try {
          final pais = await _catalogo.paisDoCanal(id);
          final serve =
              p.brasil ? pais == 'Brasil' : _paisesDoIngles.contains(pais);
          if (!serve) return;
          sim.addAll([
            for (final v in duvida)
              if (v.canalId == id) v.id
          ]);
        } catch (e) {
          falha = e;
          anotar('País do canal $id falhou: $e');
        }
      }));
    }
    // Sem nada e com falha, a lista precisa saber que não acabou.
    if (sim.isEmpty && falha is EmDescanso) throw falha!;
    return [
      for (final v in itens)
        if (sim.contains(v.id)) v
    ];
  }

  List<EmAlta> _comGostoNaFrente(List<EmAlta> l, Map<String, double> gosto) {
    final posicao = {for (final (i, a) in l.indexed) a: i};
    return [...l]..sort((a, b) {
        final d = (gosto[b.nome] ?? 0).compareTo(gosto[a.nome] ?? 0);
        return d != 0 ? d : posicao[a]!.compareTo(posicao[b]!);
      });
  }

  /// Vídeos de uma categoria, em rodadas.
  ///
  /// [porRodada] e [minimo] valem só na primeira leva (ex.: resumo do Início);
  /// as páginas seguintes sempre usam o ritmo completo.
  Future<Pagina<ItemVideo>> daCategoria(Categoria c, Periodo p, int sorteio,
          {int? porRodada, int? minimo, bool variar = false}) =>
      _rodada(plano(c, p, sorteio, variar: variar), 0, p, {},
          musica: c.ehMusica || (c.propria && generoDe(c.nome) != null),
          jogo: c.id == 'games',
          porRodada: porRodada ?? _porRodada,
          minimo: minimo ?? _minimo);

  /// [vistas] atravessa as rodadas, para a letra de uma música não aparecer
  /// depois do clipe dela.
  Future<Pagina<ItemVideo>> _rodada(
      List<Consulta> plano, int de, Periodo p, Set<String> vistas,
      {required bool musica,
      required bool jogo,
      int porRodada = _porRodada,
      int minimo = _minimo}) async {
    final agora = DateTime.now();
    final itens = <ItemVideo>[];
    var i = de;
    for (var volta = 0;
        volta < _rodadasPorLeva && i < plano.length && itens.length < minimo;
        volta++) {
      final trecho = plano.skip(i).take(porRodada).toList();
      final notas = <ItemVideo, double>{};
      final certos = <String>{};
      Object? falha;
      var falhas = 0;
      await Future.wait(trecho.map((q) async {
        try {
          final bons = _melhores(await _ler(q, p), q, p, agora,
              jogo: jogo, variar: true);
          notas.addAll(bons);
          if (q.deQuem) certos.addAll([for (final v in bons.keys) v.id]);
        } catch (e) {
          falha = e;
          falhas++;
        }
      }));
      // Repetido só entra quando a leva não trouxe nada novo.
      if (notas.keys.any((v) => !_mostrados.contains(v.id))) {
        notas.removeWhere((v, _) => _mostrados.contains(v.id));
      }
      try {
        if (falhas == trecho.length || (notas.isEmpty && falha is EmDescanso)) {
          throw falha!;
        }
        final novos = await _daOrigem(ordenar(notas), p, certos: certos);
        itens.addAll(novos.where((v) => vistas.add(chaveDaFaixa(v))));
      } catch (_) {
        // Entrega o que já tem. A próxima leva tenta este trecho de novo.
        if (itens.isEmpty) rethrow;
        break;
      }
      i += porRodada;
    }
    return Pagina(
        itens,
        i >= plano.length
            ? null
            : () => _rodada(plano, i, p, vistas, musica: musica, jogo: jogo));
  }

  /// Do mais visto ao menos visto, sem gosto nem sorteio.
  ///
  /// Junta poucas buscas já ordenadas pelo YouTube: umas abertas e umas de
  /// quem estava em alta. Assim a ordem vale na lista toda, e não por leva.
  Future<Pagina<ItemVideo>> maisVistos(Categoria c, Periodo p) {
    final base = _base(c, p, 0)
        .where((q) => q.exige == null || _biblioteca.gostoDe(q.exige!) >= 0);
    final termos = <String>{};
    final fontes = [
      for (final q in [
        ...base.where((q) => q.exige == null).take(3),
        ...base.where((q) => q.exige != null).take(4),
      ])
        if (termos.add(q.termo))
          _FonteOrdenada(q.pedaco(pula: 0, leva: 99, ordem: Ordem.maisVistos)),
    ];
    return _juntar(fontes, p, {},
        musica: c.ehMusica || (c.propria && generoDe(c.nome) != null),
        jogo: c.id == 'games');
  }

  Future<Pagina<ItemVideo>> _juntar(
      List<_FonteOrdenada> fontes, Periodo p, Set<String> vistas,
      {required bool musica, required bool jogo}) async {
    final agora = DateTime.now();
    final itens = <ItemVideo>[];
    for (var volta = 0; volta < _rodadasPorLeva && itens.length < 8; volta++) {
      // Só dá para saber o próximo mais visto com todas abertas.
      final abrir = [
        for (final f in fontes)
          if (f.espera.isEmpty && !f.acabou) f
      ];
      Object? falha;
      await Future.wait(abrir.map((f) async {
        try {
          final r = await (f.proxima?.call() ??
              _catalogo.buscar(f.q.termo, p, ordem: f.q.ordem));
          f
            ..espera =
                (_melhores(r.itens, f.q, p, agora, jogo: jogo).keys.toList()
                  ..sort(_porVistas))
            ..proxima = r.proxima
            ..acabou = r.proxima == null;
        } catch (e) {
          falha = e;
          // Uma busca ruim não derruba as outras. Uma pausa vale para todas.
          if (e is! EmDescanso) f.acabou = true;
        }
      }));
      if (falha != null &&
          (falha is EmDescanso || abrir.length == fontes.length) &&
          fontes.every((f) => f.espera.isEmpty)) {
        if (itens.isEmpty) {
          for (final f in abrir) {
            if (f.proxima == null) f.acabou = false;
          }
          throw falha!;
        }
        break;
      }
      final leva = <ItemVideo>[];
      final certos = <String>{};
      while (fontes.every((f) => f.espera.isNotEmpty || f.acabou)) {
        final com = fontes.where((f) => f.espera.isNotEmpty);
        if (com.isEmpty) break;
        final f = com.reduce(
            (a, b) => _porVistas(a.espera.first, b.espera.first) <= 0 ? a : b);
        final v = f.espera.removeAt(0);
        if (!vistas.add(chaveDaFaixa(v))) continue;
        leva.add(v);
        if (f.q.deQuem) certos.add(v.id);
      }
      itens.addAll(await _daOrigem(leva, p, certos: certos));
    }
    return Pagina(
        itens,
        fontes.every((f) => f.acabou && f.espera.isEmpty)
            ? null
            : () => _juntar(fontes, p, vistas, musica: musica, jogo: jogo));
  }

  static int _porVistas(ItemVideo a, ItemVideo b) =>
      (b.visualizacoes ?? 0).compareTo(a.visualizacoes ?? 0);

  Future<List<ItemVideo>> _ler(Consulta q, Periodo p) async {
    var r = await _catalogo.buscar(q.termo, p, ordem: q.ordem);
    for (var n = 1; n < q.pagina; n++) {
      final proxima = r.proxima;
      if (proxima == null) return const [];
      r = await proxima();
    }
    return r.itens;
  }

  /// Título com "trap" não basta: aula de "shin trap" não é música.
  /// Precisa ser de um artista conhecido ou ter cara de lançamento musical.
  static bool _ehMusica(ItemVideo v, {bool garantida = false}) =>
      ehFaixa(v) &&
      (garantida ||
          pareceMusica(v) ||
          generos.any((g) => g.artistas.any((a) => fala(v, a.nome))));

  Map<ItemVideo, double> _melhores(
      List<ItemVideo> itens, Consulta q, Periodo p, DateTime agora,
      {bool jogo = false, bool variar = false}) {
    final bons = {
      for (final v in itens)
        if (!_biblioteca.escondido(v.id) &&
            !_dispensado(v) &&
            (q.exige == null || fala(v, q.exige!)) &&
            (!jogo || q.garantida || ehDeJogo(v, _jogos)) &&
            (!q.musica || _ehMusica(v, garantida: q.exige != null)))
          (q.musica ? v.comoMusica() : v):
              nota(v, p, agora, reforco: q.reforco + _querMais(v)) +
                  (variar ? _repetido(v) : 0)
    };
    final ordem = bons.keys.toList()
      ..sort((a, b) => bons[b]!.compareTo(bons[a]!));
    return {for (final v in ordem.skip(q.pula).take(q.leva)) v: bons[v]!};
  }

  /// Parecidos com [item]: relacionados do YouTube, o mesmo artista e outros
  /// nomes do mesmo gênero e da mesma época.
  Future<List<ItemVideo>> parecidos(ItemVideo item, Periodo p,
      {int outros = 2, bool variar = false}) async {
    final agora = DateTime.now();
    final musica = pareceMusica(item);
    final gosto = _gosto();
    final consultas = <Consulta>[];
    Genero? genero;
    EmAlta? dono;
    for (final g in generos) {
      dono = g.artistas.where((a) => fala(item, a.nome)).firstOrNull;
      if (dono != null) {
        genero = _generoNaOrigem(g, p);
        break;
      }
    }
    if (genero != null && dono != null) {
      consultas.add(_doArtista(dono, gosto));
      final colegas = emAltaEm(genero.artistas, p)
          .where((a) => a.nome != dono!.nome)
          .take(9)
          .toList()
        ..shuffle(_sorte);
      consultas.addAll(colegas.take(outros).map((a) => _doArtista(a, gosto)));
    } else {
      final jogo = jogosEmAlta.where((j) => fala(item, j.nome)).firstOrNull;
      consultas.add(jogo != null && !musica
          ? Consulta('${jogo.nome} gameplay', exige: jogo.nome)
          : Consulta(assunto(item), musica: musica));
    }

    final notas = <ItemVideo, double>{};
    try {
      for (final v in await _catalogo.relacionados(item, p)) {
        if (_biblioteca.escondido(v.id) ||
            _dispensado(v) ||
            (musica && !_ehMusica(v))) {
          continue;
        }
        notas[musica ? v.comoMusica() : v] =
            nota(v, p, agora, reforco: 1) + (variar ? _repetido(v) : 0);
      }
    } catch (e) {
      anotar('Relacionados de ${item.id} falhou: $e');
    }
    // Com bastante relacionado, evita buscas extras. Pedir demais faz o
    // YouTube barrar a rede por um tempo.
    final Iterable<Consulta> buscas =
        p.origem == Origem.todas && notas.length >= 8
            ? const []
            : notas.length >= 6
                ? consultas.take(1)
                : consultas;
    final certos = <String>{};
    await Future.wait([
      for (final q in buscas)
        () async {
          try {
            final r = await _catalogo.buscar(q.termo, p, ordem: q.ordem);
            final bons = _melhores(r.itens, q, p, agora, variar: variar);
            notas.addAll(bons);
            // O dono da música pode ser de fora; os colegas já vêm certos.
            if (q.deQuem && q != consultas.first) {
              certos.addAll([for (final v in bons.keys) v.id]);
            }
          } catch (e) {
            anotar('Parecidos com "${q.termo}" falhou: $e');
          }
        }(),
    ]);
    final faixa = chaveDaFaixa(item);
    notas.removeWhere((v, _) => v.id == item.id || chaveDaFaixa(v) == faixa);
    return _daOrigem(_semRepetirId(ordenar(notas)), p, certos: certos);
  }

  /// Parecidos sem fim: quando acabam os de [item], segue pelos parecidos do
  /// que já apareceu, um canal diferente por vez.
  Future<Pagina<ItemVideo>> emSequencia(ItemVideo item, Periodo p) =>
      _sequencia([item], {simples(item.canal)}, p);

  Future<Pagina<ItemVideo>> _sequencia(
      List<ItemVideo> sementes, Set<String> canais, Periodo p) async {
    final itens = await parecidos(sementes.first, p);
    final novas = [
      for (final v in itens)
        if (canais.add(simples(v.canal))) v
    ];
    final proximas = [...sementes.skip(1), ...novas.take(3)];
    return Pagina(
        itens, proximas.isEmpty ? null : () => _sequencia(proximas, canais, p));
  }

  /// "Para você": parte do que foi visto e favoritado.
  Future<List<ItemVideo>> paraVoce(Periodo p) async {
    final sementes = <String, ItemVideo>{};
    for (final v in [
      ..._biblioteca.historico.take(8),
      ..._biblioteca.favoritos.take(16),
    ]) {
      if (!_biblioteca.pesaNoGosto(v.id) || _dispensado(v)) continue;
      // Uma semente por canal, para variar.
      sementes.putIfAbsent(simples(v.canal), () => v);
    }
    final escolhidas = sementes.values.toList()..shuffle(_sorte);
    final grupos = await Future.wait(escolhidas
        .take(2)
        .map((v) => parecidos(v, p, outros: 1, variar: true)));
    final vistos = {for (final v in _biblioteca.historico.take(60)) v.id};
    final saida = <ItemVideo>[];
    final maior = grupos.fold(0, (m, g) => max(m, g.length));
    for (var i = 0; i < maior; i++) {
      for (final g in grupos) {
        if (i < g.length && !vistos.contains(g[i].id)) saida.add(g[i]);
      }
    }
    return _semRepetirId(saida).take(14).toList();
  }

  static List<ItemVideo> _semRepetirId(List<ItemVideo> l) {
    final ids = <String>{};
    return [
      for (final v in l)
        if (ids.add(v.id)) v
    ];
  }

  /// Procura outra versão da mesma música (áudio, letra ou "- Topic").
  Future<ItemVideo?> outraVersao(
    ItemVideo original,
    Periodo p, {
    Set<String> ignorar = const {},
  }) async {
    final termo = termoParaOutraVersao(original);
    final excluidos = {...ignorar, ..._biblioteca.restritosPorIdade};
    final doPeriodo = Periodo(p.ano, somente: p.somente);
    final primeira = await _catalogo.buscar(termo, doPeriodo);
    final achada =
        escolherOutraVersao(original, primeira.itens, ignorar: excluidos);
    if (achada != null) return achada;
    // Áudios "- Topic" às vezes foram reenviados em um ano diferente do clipe.
    final anoAtual = DateTime.now().year;
    if (p.somente || p.ano < anoAtual) {
      final ampla = await _catalogo.buscar(termo, Periodo(anoAtual));
      return escolherOutraVersao(original, ampla.itens, ignorar: excluidos);
    }
    return null;
  }

  /// Em "Artista - Faixa" é o artista. No resto, o canal.
  static String assunto(ItemVideo v) {
    final corte = v.titulo.indexOf(' - ');
    if (pareceMusica(v) && corte > 1) return v.titulo.substring(0, corte);
    return v.canal.replaceAll(RegExp(r' - Topic$|VEVO$'), '');
  }
}
