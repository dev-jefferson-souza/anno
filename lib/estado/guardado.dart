import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../dados/categorias.dart';
import '../dados/filtro_ano.dart';
import '../dados/fonte_de_videos.dart';
import '../dados/playlist.dart';
import '../dados/textos.dart';
import '../player/reprodutor.dart';

enum AbrirEm {
  video('Vídeo', 'Tudo abre com imagem.'),
  automatico('Automático', 'Música abre em áudio, o resto em vídeo.'),
  audio('Áudio', 'Tudo abre só com som, gastando menos dados.');

  const AbrirEm(this.nome, this.explicacao);
  final String nome;
  final String explicacao;
}

enum Tamanho {
  minimo('Mínimo', .8),
  menor('Menor', .9),
  padrao('Padrão', 1),
  maior('Maior', 1.1);

  const Tamanho(this.nome, this.fator);
  final String nome;
  final double fator;
}

T _lerEnum<T extends Enum>(List<T> valores, String? nome, T padrao) =>
    valores.where((v) => v.name == nome).firstOrNull ?? padrao;

/// Preferências do dono do aparelho.
class Ajustes extends ChangeNotifier {
  Ajustes(this._p)
      : _escuro = _p.getBool('escuro') ?? true,
        _tamanho =
            _lerEnum(Tamanho.values, _p.getString('tamanho'), Tamanho.padrao),
        _abrirEm = _lerEnum(
            AbrirEm.values, _p.getString('abrirEm'), AbrirEm.automatico),
        _qualidade = _p.getInt('qualidade') ?? 0,
        _pularSemMusica = _p.getBool('pularSemMusica') ?? true,
        _maisVistos = _p.getBool('maisVistos') ?? false,
        _periodo = Periodo(_p.getInt('ano') ?? 2017,
            somente: _p.getBool('somente') ?? false,
            origem: Origem.values.asNameMap()[_p.getString('origem')] ??
                // Como era salvo quando só havia Brasil.
                (_p.getBool('brasil') ?? false ? Origem.brasil : Origem.todas)),
        _ligadas = _p.getStringList('categorias') ?? categoriasIniciais,
        _proprias = [
          for (final j
              in _p.getStringList('categoriasProprias') ?? const <String>[])
            Categoria.deJson(jsonDecode(j) as Map<String, Object?>)
        ];

  final SharedPreferences _p;
  bool _escuro;
  Tamanho _tamanho;
  AbrirEm _abrirEm;
  int _qualidade;
  bool _pularSemMusica;
  bool _maisVistos;
  Periodo _periodo;
  List<String> _ligadas;
  List<Categoria> _proprias;

  bool get escuro => _escuro;
  Tamanho get tamanho => _tamanho;
  AbrirEm get abrirEm => _abrirEm;
  Periodo get periodo => _periodo;

  /// Altura do vídeo. Zero é automática.
  int get qualidade => _qualidade;
  bool get jaEscolheuGostos => _p.getStringList('categorias') != null;

  List<Categoria> get todas => [...categoriasPadrao, ..._proprias];

  /// As que aparecem no Início, na ordem do dono.
  List<Categoria> get ligadas => [
        for (final id in _ligadas) ...todas.where((c) => c.id == id),
      ];

  set escuro(bool v) => _mudar(() => _escuro = v, _p.setBool('escuro', v));
  set tamanho(Tamanho v) =>
      _mudar(() => _tamanho = v, _p.setString('tamanho', v.name));
  set abrirEm(AbrirEm v) =>
      _mudar(() => _abrirEm = v, _p.setString('abrirEm', v.name));

  set qualidade(int v) =>
      _mudar(() => _qualidade = v, _p.setInt('qualidade', v));

  /// Dentro de uma categoria, ordena por visualizações.
  bool get maisVistos => _maisVistos;
  set maisVistos(bool v) =>
      _mudar(() => _maisVistos = v, _p.setBool('maisVistos', v));

  /// No modo áudio, pula conversa e silêncio dos clipes.
  bool get pularSemMusica => _pularSemMusica;
  set pularSemMusica(bool v) =>
      _mudar(() => _pularSemMusica = v, _p.setBool('pularSemMusica', v));

  set periodo(Periodo v) {
    _p.setInt('ano', v.ano);
    _p.setString('origem', v.origem.name);
    _mudar(() => _periodo = v, _p.setBool('somente', v.somente));
  }

  void alternarCategoria(String id) => _salvarLigadas(_ligadas.contains(id)
      ? [
          for (final x in _ligadas)
            if (x != id) x
        ]
      : [..._ligadas, id]);

  /// Guarda a ordem que a pessoa arrastou.
  void ordenarCategorias(List<String> ids) => _salvarLigadas([
        ...ids.where(_ligadas.contains),
        for (final x in _ligadas)
          if (!ids.contains(x)) x
      ]);

  void confirmarGostos() => _salvarLigadas(_ligadas);

  void criarCategoria(String nome) {
    final limpo = nome.trim();
    if (limpo.isEmpty) return;
    final id = 'minha:${limpo.toLowerCase()}';
    if (todas.every((c) => c.id != id)) {
      _proprias = [
        ..._proprias,
        Categoria(id, limpo, [limpo], propria: true)
      ];
      _salvarProprias();
    }
    if (!_ligadas.contains(id)) _salvarLigadas([..._ligadas, id]);
  }

  void apagarCategoria(String id) {
    _proprias = [
      for (final c in _proprias)
        if (c.id != id) c
    ];
    _salvarProprias();
    _salvarLigadas([
      for (final x in _ligadas)
        if (x != id) x
    ]);
  }

  Modo modoPara(ItemVideo v) => switch (_abrirEm) {
        AbrirEm.video => Modo.video,
        AbrirEm.audio => Modo.audio,
        AbrirEm.automatico => pareceMusica(v) ? Modo.audio : Modo.video,
      };

  void _salvarProprias() => _p.setStringList('categoriasProprias',
      [for (final c in _proprias) jsonEncode(c.paraJson())]);

  void _salvarLigadas(List<String> v) =>
      _mudar(() => _ligadas = v, _p.setStringList('categorias', v));

  void _mudar(VoidCallback f, Future<bool> _) {
    f();
    notifyListeners();
  }
}

/// Favoritos, playlists, histórico e buscas recentes, salvos no aparelho.
class Biblioteca extends ChangeNotifier {
  Biblioteca(this._p)
      : _favoritos = _ler(_p, 'favoritos'),
        _historico = _ler(_p, 'historico'),
        _playlists = [
          for (final j in _p.getStringList('playlists') ?? const <String>[])
            Playlist.deJson(jsonDecode(j) as Map<String, Object?>)
        ],
        _buscas = _p.getStringList('buscas') ?? const [],
        _escondidos = {...?_p.getStringList('escondidos')},
        _restritos = {...?_p.getStringList('restritosPorIdade')},
        _semPeso = {...?_p.getStringList('semPeso')},
        _gostos = {
          for (final n in _p.getStringList('gostaMais') ?? const <String>[])
            n: 1,
          for (final n in _p.getStringList('gostaMenos') ?? const <String>[])
            n: -1,
        };

  final SharedPreferences _p;
  List<ItemVideo> _favoritos;
  List<ItemVideo> _historico;
  List<Playlist> _playlists;
  List<String> _buscas;
  final Set<String> _escondidos;
  final Set<String> _restritos;
  final Set<String> _semPeso;
  final Map<String, int> _gostos;

  static const _maximoDeHistorico = 200;
  static const _maximoDeBuscas = 12;
  static const _maximoDeRestritos = 500;

  List<ItemVideo> get favoritos => _favoritos;
  List<ItemVideo> get historico => _historico;
  List<String> get buscas => _buscas;
  Set<String> get restritosPorIdade => Set.unmodifiable(_restritos);

  /// Vídeos que já pediram confirmação de idade. Não entram nas recomendações.
  bool restritoPorIdade(String id) => _restritos.contains(id);

  void marcarRestritoPorIdade(String id) {
    if (!_restritos.add(id)) return;
    while (_restritos.length > _maximoDeRestritos) {
      _restritos.remove(_restritos.first);
    }
    _p.setStringList('restritosPorIdade', _restritos.toList());
    notifyListeners();
  }

  /// "Não quero ver isso" ou vídeo restrito por idade: some das recomendações.
  bool escondido(String id) =>
      _escondidos.contains(id) || _restritos.contains(id);

  void esconder(String id) {
    _escondidos.add(id);
    _p.setStringList('escondidos', _escondidos.toList());
    notifyListeners();
  }

  void mostrarDeNovo(String id) {
    if (!_escondidos.remove(id)) return;
    _p.setStringList('escondidos', _escondidos.toList());
    notifyListeners();
  }

  /// Para a fila que sai de uma lista de recomendados.
  List<ItemVideo> semEscondidos(Iterable<ItemVideo> itens) => [
        for (final v in itens)
          if (!escondido(v.id)) v
      ];

  // ---- Gosto

  /// O que a pessoa disse: 1 é mais, -1 é menos. Gênero usa "genero:id".
  Map<String, int> get gostos => _gostos;
  int gostoDe(String nome) => _gostos[nome] ?? 0;

  void mudarGosto(String nome, int valor) {
    if (valor == 0) {
      _gostos.remove(nome);
    } else {
      _gostos[nome] = valor;
    }
    _guardarGosto();
  }

  /// Depois de recomeçar, o que já foi visto deixa de contar.
  bool pesaNoGosto(String id) => !_semPeso.contains(id);

  /// Esquece o que aprendeu, sem apagar histórico, favoritos nem playlists.
  void recomecarGosto() {
    _gostos.clear();
    _escondidos.clear();
    _semPeso.addAll([
      for (final v in _historico) v.id,
      for (final v in _favoritos) v.id,
    ]);
    _p.setStringList('escondidos', const []);
    _guardarGosto();
  }

  void _guardarGosto() {
    List<String> com(int valor) => [
          for (final g in _gostos.entries)
            if (g.value == valor) g.key
        ];
    _p.setStringList('gostaMais', com(1));
    _p.setStringList('gostaMenos', com(-1));
    _p.setStringList('semPeso', _semPeso.toList());
    notifyListeners();
  }

  /// Ver ou favoritar de novo volta a contar.
  void _voltaAPesar(String id) {
    if (_semPeso.remove(id)) {
      _p.setStringList('semPeso', _semPeso.toList());
    }
  }

  bool ehFavorito(String id) => _favoritos.any((v) => v.id == id);

  void alternarFavorito(ItemVideo v) {
    _voltaAPesar(v.id);
    _favoritos = ehFavorito(v.id)
        ? [
            for (final x in _favoritos)
              if (x.id != v.id) x
          ]
        : [v, ..._favoritos];
    _gravar('favoritos', _favoritos);
  }

  void registrar(ItemVideo v) {
    _voltaAPesar(v.id);
    _historico = [v, ..._historico.where((x) => x.id != v.id)]
        .take(_maximoDeHistorico)
        .toList();
    _gravar('historico', _historico);
  }

  void limparHistorico() {
    _historico = const [];
    _gravar('historico', _historico);
  }

  void lembrarBusca(String termo) {
    _buscas = [termo, ..._buscas.where((b) => b != termo)]
        .take(_maximoDeBuscas)
        .toList();
    _p.setStringList('buscas', _buscas);
    notifyListeners();
  }

  void esquecerBusca(String termo) {
    _buscas = [
      for (final b in _buscas)
        if (b != termo) b
    ];
    _p.setStringList('buscas', _buscas);
    notifyListeners();
  }

  // ---- Playlists

  List<Playlist> get playlists => _playlists;

  Playlist? playlist(String id) =>
      _playlists.where((p) => p.id == id).firstOrNull;

  /// Devolve o id da nova.
  String criarPlaylist(String nome) {
    final id = '${DateTime.now().microsecondsSinceEpoch}';
    _guardarPlaylists([Playlist(id, nome.trim()), ..._playlists]);
    return id;
  }

  void renomearPlaylist(String id, String nome) =>
      _mudarPlaylist(id, (p) => p.copia(nome: nome.trim()));

  void apagarPlaylist(String id) => _guardarPlaylists([
        for (final p in _playlists)
          if (p.id != id) p
      ]);

  /// Põe no fim, ou tira se já estava.
  void alternarNaPlaylist(String id, ItemVideo v) => _mudarPlaylist(
        id,
        (p) => p.copia(
          itens: p.tem(v.id)
              ? [
                  for (final x in p.itens)
                    if (x.id != v.id) x
                ]
              : [...p.itens, v],
        ),
      );

  void moverNaPlaylist(String id, int de, int para) =>
      _mudarPlaylist(id, (p) => p.copia(itens: mover(p.itens, de, para)));

  void _mudarPlaylist(String id, Playlist Function(Playlist) f) =>
      _guardarPlaylists([for (final p in _playlists) p.id == id ? f(p) : p]);

  void _guardarPlaylists(List<Playlist> lista) {
    _playlists = lista;
    _p.setStringList(
        'playlists', [for (final p in lista) jsonEncode(p.paraJson())]);
    notifyListeners();
  }

  void _gravar(String chave, List<ItemVideo> lista) {
    _p.setStringList(chave, [for (final v in lista) jsonEncode(v.paraJson())]);
    notifyListeners();
  }

  static List<ItemVideo> _ler(SharedPreferences p, String chave) => [
        for (final j in p.getStringList(chave) ?? const <String>[])
          ItemVideo.deJson(jsonDecode(j) as Map<String, Object?>)
      ];
}
