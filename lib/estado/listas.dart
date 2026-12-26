import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../dados/catalogo.dart';
import '../dados/categorias.dart';
import '../dados/filtro_ano.dart';
import '../dados/fonte_de_videos.dart';
import '../diagnostico.dart';
import '../recomendar/recomendador.dart';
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
    unawaited(Future.microtask(_avisar));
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
  EstadoDoInicio(this._recomendador, this._ajustes, this._biblioteca)
      : _periodo = _ajustes.periodo {
    _ajustes.addListener(_conferir);
  }

  final Recomendador _recomendador;
  final Ajustes _ajustes;
  final Biblioteca _biblioteca;
  Periodo _periodo;

  /// Muda a cada abertura do app, para a Home variar.
  int _sorteio = Random().nextInt(1000);
  final _porCategoria = <String, ListaPaginada<ItemVideo>>{};
  ListaPaginada<ItemVideo>? _recomendados;
  Set<String> _base = const {};

  /// `null` é "Tudo".
  String? _categoria;
  String? get categoria => _categoria;
  set categoria(String? v) {
    _categoria = v;
    notifyListeners();
  }

  ListaPaginada<ItemVideo> lista(Categoria c) => _porCategoria[c.id] ??=
      listaDeVideos(() => _recomendador.daCategoria(c, _periodo, _sorteio));

  /// Sai do que a pessoa viu e favoritou. `null` enquanto não há nada.
  ListaPaginada<ItemVideo>? get recomendados {
    final vistos = [for (final v in _biblioteca.historico.take(12)) v.id];
    final novos = vistos.where((id) => !_base.contains(id)).length;
    final temBase = vistos.isNotEmpty || _biblioteca.favoritos.isNotEmpty;
    // Refaz quando o gosto recente mudou de verdade, não a cada vídeo.
    if (temBase && (_recomendados == null || novos >= 5)) {
      _base = vistos.toSet();
      final p = _periodo;
      _recomendados =
          listaDeVideos(() async => Pagina(await _recomendador.paraVoce(p)));
    }
    return _recomendados;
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
