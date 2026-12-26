import 'dart:math';

import '../dados/catalogo.dart';
import '../dados/categorias.dart';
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
      this.garantida = false});

  final String termo;

  /// Nome que precisa aparecer no título ou no canal.
  final String? exige;
  final bool musica;
  final Ordem ordem;
  final double reforco;

  /// O nome exigido já diz que é da categoria, como um canal de jogos.
  final bool garantida;
}

/// Decide o que mostrar. Não conhece o YouTube, só o [Catalogo].
class Recomendador {
  Recomendador(this._catalogo, this._biblioteca, {Random? sorte})
      : _sorte = sorte ?? Random();

  final Catalogo _catalogo;
  final Biblioteca _biblioteca;
  final Random _sorte;

  static const _porRodada = 3;
  static const _porConsulta = 4;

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
            if (fala(v, a.nome)) {
              pesos.update(a.nome, (x) => x + peso, ifAbsent: () => peso);
            }
          }
        }
      }
    }

    somar(_biblioteca.favoritos.take(60), 3);
    somar(_biblioteca.historico.take(60), 1);
    return pesos;
  }

  List<Genero> _generosPorGosto(Map<String, double> gosto) {
    double peso(Genero g) =>
        g.artistas.fold(0, (s, a) => s + (gosto[a.nome] ?? 0));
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
        reforco: min(gosto[a.nome] ?? 0, 5) * .15,
      );

  /// O plano de buscas de uma categoria, do mais importante ao resto.
  List<Consulta> plano(Categoria c, Periodo p, int sorteio) {
    final gosto = _gosto();
    final genero = c.propria ? generoDe(c.nome) : null;
    final geral = [
      for (var i = 0; i < c.termos.length; i++)
        Consulta(c.termoPara(p.ano, sorteio + i), musica: c.ehMusica),
    ];

    if (genero != null) {
      return [
        for (final a in _comGostoNaFrente(emAltaEm(genero.artistas, p), gosto))
          _doArtista(a, gosto),
        Consulta('${c.nome} ${p.ano}', musica: true),
      ];
    }
    if (c.ehMusica) {
      final ordem = [
        for (final g in _generosPorGosto(gosto))
          if (!p.brasil || generosDoBrasil.contains(g.id)) g
      ];
      final temGosto = gosto.isNotEmpty;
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
      for (var volta = 0; volta < 6; volta++) {
        for (final (fila, vezes) in filas) {
          for (final a in fila.skip(volta * vezes).take(vezes)) {
            if (vistos.add(a.nome)) saida.add(_doArtista(a, gosto));
          }
        }
      }
      return [...saida, ...geral];
    }
    final ehJogo = c.id == 'games';
    final nomes = [
      for (final e in switch (c.id) {
        'games' => emAltaEm(p.brasil ? gamersDoBrasil : jogosEmAlta, p),
        'filmes' => emAltaEm(telasEmAlta, p),
        _ => emAltaEm(canaisEmAlta[c.id] ?? const [], p),
      })
        // Filme de fora com canal daqui também vale. O país decide depois.
        if (!p.brasil ||
            ehJogo ||
            c.id == 'filmes' ||
            nomesDoBrasil.contains(e.nome))
          e
    ];
    final jogosDaqui = [
      if (p.brasil && ehJogo)
        for (final j in emAltaEm(jogosEmAlta, p).take(8))
          Consulta('${j.nome} gameplay português', exige: j.nome),
    ];
    if (nomes.isEmpty) {
      return [
        for (final g in geral) g,
        for (final g in geral) Consulta(g.termo, ordem: Ordem.maisVistos),
        if (c.propria) Consulta('${c.nome} ${p.ano}'),
      ];
    }
    final extra = switch (c.id) {
      'games' when !p.brasil => ' gameplay',
      'filmes' => p.brasil ? ' trailer dublado' : ' trailer',
      _ => '',
    };
    // Os quatro mais fortes ficam; o resto varia a cada abertura.
    final variam = nomes.skip(4).take(14).toList()..shuffle(Random(sorteio));
    return [
      for (final (i, e) in [...nomes.take(4), ...variam].indexed) ...[
        Consulta(e.busca == null ? '${e.nome}$extra' : '${e.nome} ${e.busca}',
            exige: e.nome, garantida: ehJogo && p.brasil),
        if (i < jogosDaqui.length) jogosDaqui[i],
      ],
      ...geral,
    ];
  }

  static final _jogos = [for (final j in jogosEmAlta) j.nome];

  /// Quem com certeza é daqui, sem precisar perguntar o país.
  static final _daqui = [
    ...nomesDoBrasil,
    for (final g in gamersDoBrasil) g.nome,
    for (final g in generos)
      if (generosDoBrasil.contains(g.id))
        for (final a in g.artistas) a.nome,
  ].map(simples).toSet();

  static const _paisesPorVez = 6;

  /// Tira o que não é de canal brasileiro. O título não serve de pista: o
  /// YouTube traduz os de fora. Perguntar custa, então vai do melhor ao pior
  /// e para em [_paisesPorVez] canais novos.
  Future<List<ItemVideo>> _soDaqui(List<ItemVideo> itens, Periodo p) async {
    if (!p.brasil) return itens;
    final brasileiros = <String, bool>{};
    final perguntar = <String>{};
    for (final v in itens) {
      final nome =
          simples(v.canal).replaceAll(RegExp(r' ?(vevo|topic|oficial)$'), '');
      final id = v.canalId;
      if (_daqui.contains(nome)) {
        brasileiros[v.canal] = true;
      } else if (id != null && perguntar.length < _paisesPorVez) {
        perguntar.add(id);
      }
    }
    final daqui = <String>{};
    await Future.wait(perguntar.map((id) async {
      try {
        if (await _catalogo.paisDoCanal(id) == 'Brasil') daqui.add(id);
      } catch (e) {
        anotar('País do canal $id falhou: $e');
      }
    }));
    return [
      for (final v in itens)
        if ((brasileiros[v.canal] ?? false) || daqui.contains(v.canalId)) v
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
  Future<Pagina<ItemVideo>> daCategoria(Categoria c, Periodo p, int sorteio) =>
      _rodada(plano(c, p, sorteio), 0, p,
          reserva: () => _catalogo.buscar(c.termoPara(p.ano, sorteio), p),
          musica: c.ehMusica || (c.propria && generoDe(c.nome) != null),
          jogo: c.id == 'games');

  Future<Pagina<ItemVideo>> _rodada(List<Consulta> plano, int de, Periodo p,
      {required Future<Pagina<ItemVideo>> Function() reserva,
      required bool musica,
      required bool jogo}) async {
    final agora = DateTime.now();
    final trecho = plano.skip(de).take(_porRodada).toList();
    final notas = <ItemVideo, double>{};
    Object? falha;
    var falhas = 0;
    await Future.wait(trecho.map((q) async {
      try {
        final r = await _catalogo.buscar(q.termo, p, ordem: q.ordem);
        notas.addAll(_melhores(r.itens, q, p, agora, jogo: jogo));
      } catch (e) {
        falha = e;
        falhas++;
      }
    }));
    if (trecho.isNotEmpty && falhas == trecho.length) throw falha!;
    var itens = await _soDaqui(ordenar(notas), p);
    final proximo = de + _porRodada;
    final acabou = proximo >= plano.length;
    if (itens.length < 5) {
      // Categoria que ninguém preencheu bem: volta para a busca simples.
      final r = await reserva();
      final ids = {for (final v in itens) v.id};
      itens = [
        ...itens,
        ...await _soDaqui([
          for (final v in r.itens)
            if (!_biblioteca.escondido(v.id) &&
                (!musica || _ehMusica(v)) &&
                (!jogo || ehDeJogo(v, _jogos)) &&
                ids.add(v.id))
              musica ? v.comoMusica() : v
        ], p),
      ];
      if (acabou) return Pagina(itens, r.proxima);
    }
    return Pagina(
        itens,
        acabou
            ? null
            : () => _rodada(plano, proximo, p,
                reserva: reserva, musica: musica, jogo: jogo));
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
      {bool jogo = false}) {
    final bons = {
      for (final v in itens)
        if (!_biblioteca.escondido(v.id) &&
            (q.exige == null || fala(v, q.exige!)) &&
            (!jogo || q.garantida || ehDeJogo(v, _jogos)) &&
            (!q.musica || _ehMusica(v, garantida: q.exige != null)))
          (q.musica ? v.comoMusica() : v): nota(v, p, agora, reforco: q.reforco)
    };
    final ordem = bons.keys.toList()
      ..sort((a, b) => bons[b]!.compareTo(bons[a]!));
    return {
      for (final v in ordem.take(q.exige == null ? 12 : _porConsulta))
        v: bons[v]!
    };
  }

  /// Parecidos com [item]: relacionados do YouTube, o mesmo artista e outros
  /// nomes do mesmo gênero e da mesma época.
  Future<List<ItemVideo>> parecidos(ItemVideo item, Periodo p,
      {int outros = 3}) async {
    final agora = DateTime.now();
    final musica = pareceMusica(item);
    final gosto = _gosto();
    final consultas = <Consulta>[];
    Genero? genero;
    EmAlta? dono;
    for (final g in generos) {
      dono = g.artistas.where((a) => fala(item, a.nome)).firstOrNull;
      if (dono != null) {
        genero = g;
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
        if (_biblioteca.escondido(v.id) || (musica && !_ehMusica(v))) continue;
        notas[musica ? v.comoMusica() : v] = nota(v, p, agora, reforco: 1);
      }
    } catch (e) {
      anotar('Relacionados de ${item.id} falhou: $e');
    }
    // Com bastante relacionado, uma busca basta. Pedir demais faz o YouTube
    // barrar por um tempo.
    final buscas = notas.length >= 8 ? consultas.take(1) : consultas;
    await Future.wait([
      for (final q in buscas)
        () async {
          try {
            final r = await _catalogo.buscar(q.termo, p, ordem: q.ordem);
            notas.addAll(_melhores(r.itens, q, p, agora));
          } catch (e) {
            anotar('Parecidos com "${q.termo}" falhou: $e');
          }
        }(),
    ]);
    final faixa = chaveDaFaixa(item);
    notas.removeWhere((v, _) => v.id == item.id || chaveDaFaixa(v) == faixa);
    return _soDaqui(_semRepetirId(ordenar(notas)), p);
  }

  /// "Para você": parte do que foi visto e favoritado.
  Future<List<ItemVideo>> paraVoce(Periodo p) async {
    final sementes = <String, ItemVideo>{};
    for (final v in [
      ..._biblioteca.historico.take(8),
      ..._biblioteca.favoritos.take(16),
    ]) {
      // Uma semente por canal, para variar.
      sementes.putIfAbsent(simples(v.canal), () => v);
    }
    final escolhidas = sementes.values.toList()..shuffle(_sorte);
    final grupos = await Future.wait(
        escolhidas.take(2).map((v) => parecidos(v, p, outros: 2)));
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

  /// Em "Artista - Faixa" é o artista. No resto, o canal.
  static String assunto(ItemVideo v) {
    final corte = v.titulo.indexOf(' - ');
    if (pareceMusica(v) && corte > 1) return v.titulo.substring(0, corte);
    return v.canal.replaceAll(RegExp(r' - Topic$|VEVO$'), '');
  }
}
