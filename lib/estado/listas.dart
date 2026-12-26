import 'dart:math';

import 'package:flutter/foundation.dart';

import '../dados/catalogo.dart';
import '../dados/categorias.dart';
import '../dados/filtro_ano.dart';
import '../dados/fonte_de_videos.dart';
import '../diagnostico.dart';
import 'guardado.dart';

/// Lista que carrega aos poucos. Só busca quando alguém pede.
class ListaPaginada<T> extends ChangeNotifier {
  ListaPaginada(this._primeira, this._id);

  final Future<Pagina<T>> Function() _primeira;
  final Object Function(T) _id;

  final _vistos = <Object>{};

  /// Quem já apareceu na tela, para não animar de novo.
  final memoria = <Object>{};

  List<T> itens = const [];
  bool carregando = false;
  bool comecou = false;
  String? erro;
  Future<Pagina<T>> Function()? _proxima;
  bool _descartada = false;

  bool get temMais => _proxima != null;
  bool get vazia => comecou && !carregando && erro == null && itens.isEmpty;

  void garantir() {
    if (!comecou) recarregar();
  }

  Future<void> recarregar() {
    comecou = true;
    _vistos.clear();
    itens = const [];
    return _buscar(_primeira);
  }

  Future<void> mais() async {
    final p = _proxima;
    if (p != null && !carregando) await _buscar(p);
  }

  Future<void> _buscar(Future<Pagina<T>> Function() pedido) async {
    carregando = true;
    erro = null;
    // Pode ser chamado durante a montagem de uma tela.
    Future.microtask(_avisar);
    try {
      final p = await pedido();
      final novos = [
        for (final x in p.itens)
          if (_vistos.add(_id(x))) x
      ];
      itens = [...itens, ...novos];
      // Uma página sem nada novo encerra, para não rodar sem fim.
      _proxima = novos.isEmpty ? null : p.proxima;
    } catch (e) {
      erro = '$e';
      _proxima = null;
      anotar('ERRO ao carregar: $e');
    }
    carregando = false;
    _avisar();
  }

  void _avisar() {
    if (!_descartada) notifyListeners();
  }

  @override
  void dispose() {
    _descartada = true;
    super.dispose();
  }
}

ListaPaginada<ItemVideo> listaDeVideos(
        Future<Pagina<ItemVideo>> Function() primeira) =>
    ListaPaginada(primeira, (v) => v.id);

/// O que o Início mostra. Refaz tudo quando o período muda.
class EstadoDoInicio extends ChangeNotifier {
  EstadoDoInicio(this._catalogo, this._ajustes, this._biblioteca)
      : _periodo = _ajustes.periodo {
    _ajustes.addListener(_conferir);
  }

  final Catalogo _catalogo;
  final Ajustes _ajustes;
  final Biblioteca _biblioteca;
  Periodo _periodo;

  /// Muda a cada abertura do app, para a Home variar.
  int _sorteio = Random().nextInt(1000);
  final _porCategoria = <String, ListaPaginada<ItemVideo>>{};
  ListaPaginada<ItemVideo>? _recomendados;

  /// `null` é "Tudo".
  String? _categoria;
  String? get categoria => _categoria;
  set categoria(String? v) {
    _categoria = v;
    notifyListeners();
  }

  ListaPaginada<ItemVideo> lista(Categoria c) =>
      _porCategoria[c.id] ??= listaDeVideos(() async {
        final p = await _catalogo.buscar(
            c.termoPara(_periodo.ano, _sorteio), _periodo);
        return c.ehMusica ? _marcarMusica(p) : p;
      });

  static Pagina<ItemVideo> _marcarMusica(Pagina<ItemVideo> p) => Pagina(
        [for (final v in p.itens) v.comoMusica()],
        p.proxima == null
            ? null
            : () async => _marcarMusica(await p.proxima!()),
      );

  /// Sai do que a pessoa viu e favoritou. `null` enquanto não há nada.
  ListaPaginada<ItemVideo>? get recomendados {
    if (_recomendados == null && _sementes.isNotEmpty) {
      _recomendados = listaDeVideos(() async => Pagina(await _recomendar()));
    }
    return _recomendados;
  }

  List<ItemVideo> get _sementes => {
        for (final v in [
          ..._biblioteca.historico.take(6),
          ..._biblioteca.favoritos.take(10),
        ])
          v.id: v
      }.values.toList();

  Future<List<ItemVideo>> _recomendar() async {
    final sementes = _sementes..shuffle(Random(_sorteio));
    final grupos = await Future.wait(sementes.take(2).map((v) => _catalogo
        .relacionados(v, _periodo)
        .catchError((Object _) => <ItemVideo>[])));
    final recentes = {for (final v in _biblioteca.historico.take(30)) v.id};
    final saida = <String, ItemVideo>{};
    // Intercala as sementes, para uma não dominar.
    final maior = grupos.fold(0, (m, g) => max(m, g.length));
    for (var i = 0; i < maior; i++) {
      for (final g in grupos) {
        if (i < g.length && !recentes.contains(g[i].id)) {
          saida.putIfAbsent(g[i].id, () => g[i]);
        }
      }
    }
    return saida.values.take(12).toList();
  }

  Future<void> atualizar() async {
    _sorteio = Random().nextInt(1000);
    _limpar();
    notifyListeners();
  }

  void _conferir() {
    final novo = _ajustes.periodo;
    if (novo.ano != _periodo.ano || novo.somente != _periodo.somente) {
      _periodo = novo;
      _limpar();
    }
    if (_categoria != null &&
        _ajustes.ligadas.every((c) => c.id != _categoria)) {
      _categoria = null;
    }
    notifyListeners();
  }

  void _limpar() {
    // Quem ainda mostra uma lista antiga solta sozinho na próxima montagem.
    _porCategoria.clear();
    _recomendados = null;
  }

  @override
  void dispose() {
    _ajustes.removeListener(_conferir);
    super.dispose();
  }
}
