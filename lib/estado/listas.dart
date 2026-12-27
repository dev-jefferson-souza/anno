import 'dart:async';
import 'dart:math';

import 'package:flutter/foundation.dart';

import '../dados/catalogo.dart';
import '../dados/categorias.dart';
import '../dados/descanso.dart';
import '../dados/filtro_ano.dart';
import '../dados/fonte_de_videos.dart';
import '../diagnostico.dart';
import '../recomendar/recomendador.dart';
import 'guardado.dart';

/// Lista que carrega aos poucos. Só busca quando alguém pede.
class ListaPaginada<T> extends ChangeNotifier {
  ListaPaginada(this._primeira, this._id, {this.insiste = 1});

  final Future<Pagina<T>> Function() _primeira;
  final Object Function(T) _id;

  /// Quantas levas seguidas sem novidade até parar e perguntar.
  final int insiste;

  final _vistos = <Object>{};

  /// Quem já apareceu na tela, para não animar de novo.
  final memoria = <Object>{};

  List<T> itens = const [];
  bool carregando = false;
  bool comecou = false;
  String? erro;
  Future<Pagina<T>> Function()? _proxima;
  bool _descartada = false;
  int _semNovidade = 0;
  Timer? _volta;

  /// Há mais onde procurar, mas as últimas levas vieram vazias.
  bool get cansou => _semNovidade >= insiste && _proxima != null;

  /// Pode seguir sozinha quando a rolagem chega perto do fim.
  bool get temMais => _proxima != null && erro == null && !cansou;
  bool get acabou => comecou && !carregando && erro == null && _proxima == null;
  bool get vazia => comecou && !carregando && erro == null && itens.isEmpty;

  void garantir() {
    if (!comecou) recarregar();
  }

  Future<void> recarregar() {
    comecou = true;
    _proxima = null;
    _semNovidade = 0;
    _vistos.clear();
    itens = const [];
    return _buscar(_primeira);
  }

  Future<void> mais() async {
    final p = _proxima;
    if (p != null && !carregando) await _buscar(p);
  }

  /// Depois de um erro ou de parar por falta de novidade.
  Future<void> continuar() {
    _semNovidade = 0;
    return _proxima == null ? recarregar() : mais();
  }

  Future<void> _buscar(Future<Pagina<T>> Function() pedido) async {
    _volta?.cancel();
    carregando = true;
    erro = null;
    // Pode ser chamado durante a montagem de uma tela.
    unawaited(Future.microtask(_avisar));
    try {
      var p = await pedido();
      while (true) {
        final novos = [
          for (final x in p.itens)
            if (_vistos.add(_id(x))) x
        ];
        itens = [...itens, ...novos];
        _proxima = p.proxima;
        _semNovidade = novos.isEmpty ? _semNovidade + 1 : 0;
        if (novos.isNotEmpty || _proxima == null || cansou || _descartada) {
          break;
        }
        p = await _proxima!();
      }
    } catch (e) {
      erro = '$e';
      // O que falhou fica guardado, para tentar de novo do mesmo ponto.
      _proxima ??= itens.isEmpty ? null : pedido;
      anotar('ERRO ao carregar: $e');
      if (e is EmDescanso) {
        _volta = Timer(e.falta + const Duration(seconds: 2), () {
          if (hasListeners) unawaited(continuar());
        });
      }
    }
    carregando = false;
    _avisar();
  }

  void _avisar() {
    if (!_descartada) notifyListeners();
  }

  @override
  void dispose() {
    _volta?.cancel();
    _descartada = true;
    super.dispose();
  }
}

ListaPaginada<ItemVideo> listaDeVideos(
        Future<Pagina<ItemVideo>> Function() primeira) =>
    ListaPaginada(primeira, (v) => v.id, insiste: 2);

/// O que o Início mostra. Refaz tudo quando o período muda.
class EstadoDoInicio extends ChangeNotifier {
  EstadoDoInicio(this._recomendador, this._ajustes, this._biblioteca,
      {DateTime Function()? agora})
      : _periodo = _ajustes.periodo,
        _sorteio = sorteioDoDia((agora ?? DateTime.now)()) {
    _ajustes.addListener(_conferir);
  }

  /// Mesma semente ao longo do dia: reabrir o app aproveita o cache sem
  /// refazer buscas. Puxar para atualizar troca na hora.
  static int sorteioDoDia(DateTime data) =>
      (data.year * 400 + data.month * 32 + data.day) % 1000;

  final Recomendador _recomendador;
  final Ajustes _ajustes;
  final Biblioteca _biblioteca;
  final _aleatorio = Random();
  Periodo _periodo;

  int _sorteio;

  /// Liga na primeira vez que a pessoa atualiza.
  bool _variar = false;

  /// Muda quando tudo é refeito, para uma atualização antiga não valer mais.
  int _geracao = 0;
  final _porCategoria = <String, ListaPaginada<ItemVideo>>{};
  final _maisVistos = <String, ListaPaginada<ItemVideo>>{};
  ListaPaginada<ItemVideo>? _recomendados;
  Set<String> _base = const {};

  /// `null` é "Tudo".
  String? _categoria;
  String? get categoria => _categoria;
  set categoria(String? v) {
    _categoria = v;
    notifyListeners();
  }

  ListaPaginada<ItemVideo> lista(Categoria c) =>
      _porCategoria[c.id] ??= _nova(c);

  ListaPaginada<ItemVideo> _nova(Categoria c) =>
      listaDeVideos(() => _recomendador.daCategoria(c, _periodo, _sorteio,
          porRodada: 1, minimo: c.ehMusica ? 5 : 4, variar: _variar));

  ListaPaginada<ItemVideo> maisVistos(Categoria c) => _maisVistos[c.id] ??=
      listaDeVideos(() => _recomendador.maisVistos(c, _periodo));

  /// Sai do que a pessoa viu e favoritou. `null` enquanto não há nada.
  ListaPaginada<ItemVideo>? get recomendados {
    final vistos = [
      for (final v in _biblioteca.historico.take(12))
        if (_biblioteca.pesaNoGosto(v.id)) v.id
    ];
    final novos = vistos.where((id) => !_base.contains(id)).length;
    final temBase = vistos.isNotEmpty ||
        _biblioteca.favoritos.any((v) => _biblioteca.pesaNoGosto(v.id));
    // Refaz quando o gosto recente mudou de verdade, não a cada vídeo.
    if (temBase && (_recomendados == null || novos >= 5)) {
      _base = vistos.toSet();
      _recomendados = _novosRecomendados();
    }
    if (!temBase) _recomendados = null;
    return _recomendados;
  }

  ListaPaginada<ItemVideo> _novosRecomendados() {
    final p = _periodo;
    return listaDeVideos(() async => Pagina(await _recomendador.paraVoce(p)));
  }

  /// A pessoa puxou para atualizar: traz outros vídeos.
  ///
  /// O que está na tela só sai quando o novo chega. `false` quando não veio
  /// nada, e aí tudo fica como estava.
  Future<bool> atualizar() async {
    final geracao = ++_geracao;
    final ligadas = _ajustes.ligadas;
    final escolhida = ligadas.where((c) => c.id == _categoria).firstOrNull;
    _recomendador.jaMostrados([
      for (final l in _porCategoria.values)
        for (final v in l.itens) v.id,
      for (final v in _recomendados?.itens ?? const <ItemVideo>[]) v.id,
    ]);
    _sorteio = (_sorteio + 1 + _aleatorio.nextInt(999)) % 1000;
    _variar = true;

    var mudou = false;
    Future<void> trocar(
        ListaPaginada<ItemVideo> nova, void Function() por) async {
      await nova.recarregar();
      if (geracao != _geracao || nova.itens.isEmpty) return;
      mudou = true;
      por();
      notifyListeners();
    }

    if (escolhida != null) {
      final c = escolhida;
      if (_ajustes.maisVistos) {
        final nova = listaDeVideos(() => _recomendador.maisVistos(c, _periodo));
        await trocar(nova, () => _maisVistos[c.id] = nova);
      } else {
        final nova = _nova(c);
        await trocar(nova, () => _porCategoria[c.id] = nova);
      }
      return mudou || geracao != _geracao;
    }

    // Só o topo é buscado agora. O resto se refaz quando a rolagem chegar.
    final topo = [
      ligadas.where((c) => !c.ehMusica).firstOrNull,
      ligadas.where((c) => c.ehMusica).firstOrNull,
    ].nonNulls.toList();
    final paraVoce = _recomendados == null ? null : _novosRecomendados();
    await Future.wait([
      for (final c in topo)
        () {
          final nova = _nova(c);
          return trocar(nova, () => _porCategoria[c.id] = nova);
        }(),
      if (paraVoce != null) trocar(paraVoce, () => _recomendados = paraVoce),
    ]);
    if (geracao != _geracao) return true;
    if (mudou) {
      final ids = {for (final c in topo) c.id};
      _porCategoria.removeWhere((id, _) => !ids.contains(id));
      notifyListeners();
    }
    return mudou;
  }

  /// O gosto mudou: o que está na tela não serve mais.
  void refazer() {
    _sorteio = Random().nextInt(1000);
    _limpar();
    notifyListeners();
  }

  void _conferir() {
    final novo = _ajustes.periodo;
    if (novo != _periodo) {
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
    _geracao++;
    _porCategoria.clear();
    _maisVistos.clear();
    _recomendados = null;
  }

  @override
  void dispose() {
    _ajustes.removeListener(_conferir);
    super.dispose();
  }
}
