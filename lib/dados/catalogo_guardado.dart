import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'catalogo.dart';
import 'filtro_ano.dart';
import 'fonte_de_videos.dart';

class _ProximaEmMemoria {
  const _ProximaEmMemoria(this.pedir, this.salvoEm);

  final Future<Pagina<ItemVideo>> Function() pedir;
  final DateTime salvoEm;
}

/// Guarda por uns dias o resultado das buscas, canais e relacionados.
///
/// O que bombava em 2017 não muda de um dia para o outro. Assim o Início abre
/// na hora, gasta menos dados e não enche o YouTube de pedidos.
class CatalogoGuardado implements Catalogo {
  CatalogoGuardado(this._fonte, this._p, {DateTime Function()? agora})
      : _agora = agora ?? DateTime.now;

  final Catalogo _fonte;
  final SharedPreferences _p;
  final DateTime Function() _agora;

  /// Ano que já acabou não ganha vídeo novo.
  static const _doPassado = Duration(days: 30);
  static const _doAnoAtual = Duration(days: 4);
  static const _validadeContinuacao = Duration(minutes: 30);
  static const _maximo = 400;
  static const _prefixo = 'busca|';
  static const _prefixoCanal = 'canal|';
  static const _prefixoRel = 'rel|';
  static const _prefixoDoPais = 'pais|';

  /// Evita disparar dois pedidos iguais ao mesmo tempo.
  final _emVooPagina = <String, Future<Pagina<ItemVideo>>>{};
  final _emVooRel = <String, Future<List<ItemVideo>>>{};
  final _emVooPais = <String, Future<String>>{};

  /// Continuações vivas em memória, para paginar sem refazer a página 1.
  final _proximas = <String, _ProximaEmMemoria>{};

  @override
  Future<Pagina<ItemVideo>> buscar(String termo, Periodo periodo,
          {Ordem ordem = Ordem.relevancia}) =>
      _folha(
        '$_prefixo${periodo.rotulo}|${ordem.name}|$termo',
        1,
        periodo,
        () => _fonte.buscar(termo, periodo, ordem: ordem),
        usarContinuacaoDeBusca: true,
      );

  @override
  Future<Pagina<ItemVideo>>? continuarBusca(
          String continuacao, Periodo periodo) =>
      _fonte.continuarBusca(continuacao, periodo);

  /// Uma página de busca ou canal. As seguintes também ficam guardadas.
  Future<Pagina<ItemVideo>> _folha(
    String base,
    int n,
    Periodo periodo,
    Future<Pagina<ItemVideo>> Function() pedir, {
    bool usarContinuacaoDeBusca = false,
  }) {
    final chave = n == 1 ? base : '$base|$n';
    return _emVooPagina[chave] ??= _folhaInterna(
      base,
      chave,
      n,
      periodo,
      pedir,
      usarContinuacaoDeBusca: usarContinuacaoDeBusca,
    ).whenComplete(() {
      _emVooPagina.remove(chave);
    });
  }

  Future<Pagina<ItemVideo>> _folhaInterna(
    String base,
    String chave,
    int n,
    Periodo periodo,
    Future<Pagina<ItemVideo>> Function() pedir, {
    required bool usarContinuacaoDeBusca,
  }) async {
    final salvo = _p.getString(chave);
    final velho = salvo == null ? null : _abrir(salvo);

    Pagina<ItemVideo> guardada(
      List<ItemVideo> itens,
      DateTime quando,
      String? continuacao,
    ) =>
        Pagina(
          itens,
          () => _folha(
            base,
            n + 1,
            periodo,
            () => _continuarSemRefazer(
              chave,
              periodo,
              quando,
              continuacao,
              pedir,
              usarContinuacaoDeBusca: usarContinuacaoDeBusca,
            ),
            usarContinuacaoDeBusca: usarContinuacaoDeBusca,
          ),
          continuacao,
        );

    final validade = periodo.fim.isBefore(_agora()) ? _doPassado : _doAnoAtual;
    if (velho != null && _agora().difference(velho.quando) < validade) {
      return guardada(velho.itens, velho.quando, velho.continuacao);
    }
    final Pagina<ItemVideo> r;
    try {
      r = await pedir();
    } catch (_) {
      // Melhor o de uns dias atrás do que nada.
      if (velho != null) {
        return guardada(velho.itens, velho.quando, velho.continuacao);
      }
      rethrow;
    }
    final agora = _agora();
    if (r.proxima != null) {
      _guardarProximaEmMemoria(chave, r.proxima!, agora);
    } else {
      _proximas.remove(chave);
    }
    if (r.itens.isNotEmpty) {
      await _limpar();
      await _p.setString(
          chave,
          jsonEncode({
            'em': agora.millisecondsSinceEpoch,
            if (r.continuacao != null) 'cont': r.continuacao,
            'itens': [
              for (final v in r.itens) {...v.paraJson(), 'data': v.dataTexto}
            ],
          }));
    }
    final proxima = r.proxima;
    return Pagina(
      r.itens,
      proxima == null
          ? null
          : () => _folha(
                base,
                n + 1,
                periodo,
                proxima,
                usarContinuacaoDeBusca: usarContinuacaoDeBusca,
              ),
      r.continuacao,
    );
  }

  Future<Pagina<ItemVideo>> _continuarSemRefazer(
    String chaveAnterior,
    Periodo periodo,
    DateTime quando,
    String? continuacao,
    Future<Pagina<ItemVideo>> Function() pedirAnterior, {
    required bool usarContinuacaoDeBusca,
  }) async {
    final agora = _agora();
    final viva = _proximas[chaveAnterior];
    if (viva != null && agora.difference(viva.salvoEm) < _validadeContinuacao) {
      try {
        final r = await viva.pedir();
        if (r.itens.isNotEmpty) return r;
      } catch (_) {
        _proximas.remove(chaveAnterior);
      }
    }
    if (usarContinuacaoDeBusca &&
        continuacao != null &&
        agora.difference(quando) < _validadeContinuacao) {
      final direta = _fonte.continuarBusca(continuacao, periodo);
      if (direta != null) {
        try {
          final r = await direta;
          if (r.itens.isNotEmpty) return r;
        } catch (_) {
          // Token venceu: cai para o caminho completo abaixo.
        }
      }
    }
    final proxima = (await pedirAnterior()).proxima;
    return proxima == null ? const Pagina([]) : proxima();
  }

  void _guardarProximaEmMemoria(
    String chave,
    Future<Pagina<ItemVideo>> Function() pedir,
    DateTime agora,
  ) {
    _proximas.remove(chave);
    _proximas[chave] = _ProximaEmMemoria(pedir, agora);
    while (_proximas.length > 80) {
      _proximas.remove(_proximas.keys.first);
    }
  }

  static ({DateTime quando, List<ItemVideo> itens, String? continuacao}) _abrir(
      String salvo) {
    final j = jsonDecode(salvo) as Map<String, Object?>;
    return (
      quando: DateTime.fromMillisecondsSinceEpoch(j['em']! as int),
      continuacao: j['cont'] as String?,
      itens: [
        for (final x in j['itens']! as List)
          ItemVideo.deJson((x as Map).cast<String, Object?>())
      ],
    );
  }

  static final _data = RegExp(r'^\{"em":(\d+)');

  static bool _ehChaveTemporaria(String k) =>
      k.startsWith(_prefixo) ||
      k.startsWith(_prefixoCanal) ||
      k.startsWith(_prefixoRel);

  Future<void> _limpar() async {
    final chaves = _p.getKeys().where(_ehChaveTemporaria).toList();
    if (chaves.length < _maximo) return;
    // A data é o começo do texto. Abrir centenas de listas travaria a tela.
    int idade(String k) =>
        int.tryParse(_data.firstMatch(_p.getString(k)!)?.group(1) ?? '') ?? 0;
    final porIdade = {for (final k in chaves) k: idade(k)};
    chaves.sort((a, b) => porIdade[a]!.compareTo(porIdade[b]!));
    for (final k in chaves.take(_maximo ~/ 3)) {
      await _p.remove(k);
    }
  }

  @override
  Future<List<String>> sugestoes(String inicio) => _fonte.sugestoes(inicio);

  @override
  Future<List<ItemVideo>> relacionados(ItemVideo item, Periodo periodo) {
    if (periodo.somente) return Future.value(const []);
    final chave = '$_prefixoRel${periodo.rotulo}|${item.id}';
    return _emVooRel[chave] ??=
        _relacionadosInterno(chave, item, periodo).whenComplete(() {
      _emVooRel.remove(chave);
    });
  }

  Future<List<ItemVideo>> _relacionadosInterno(
      String chave, ItemVideo item, Periodo periodo) async {
    final salvo = _p.getString(chave);
    final velho = salvo == null ? null : _abrir(salvo);
    final validade = periodo.fim.isBefore(_agora()) ? _doPassado : _doAnoAtual;
    if (velho != null && _agora().difference(velho.quando) < validade) {
      return velho.itens;
    }
    final List<ItemVideo> r;
    try {
      r = await _fonte.relacionados(item, periodo);
    } catch (_) {
      if (velho != null) return velho.itens;
      rethrow;
    }
    if (r.isNotEmpty) {
      await _limpar();
      await _p.setString(
          chave,
          jsonEncode({
            'em': _agora().millisecondsSinceEpoch,
            'itens': [
              for (final v in r) {...v.paraJson(), 'data': v.dataTexto}
            ],
          }));
    }
    return r;
  }

  @override
  Future<Pagina<ItemVideo>> canal(String id, String nome, Periodo periodo) =>
      _folha(
        '$_prefixoCanal${periodo.rotulo}|$id',
        1,
        periodo,
        () => _fonte.canal(id, nome, periodo),
      );

  @override
  Future<({String id, String nome})?> donoDe(ItemVideo item) =>
      _fonte.donoDe(item);

  /// O país de um canal não muda, então fica guardado de vez.
  @override
  Future<String> paisDoCanal(String canalId) {
    final chave = '$_prefixoDoPais$canalId';
    final salvo = _p.getString(chave);
    if (salvo != null) return Future.value(salvo);
    return _emVooPais[canalId] ??= _buscarPais(chave, canalId).whenComplete(() {
      _emVooPais.remove(canalId);
    });
  }

  Future<String> _buscarPais(String chave, String canalId) async {
    final pais = await _fonte.paisDoCanal(canalId);
    await _p.setString(chave, pais);
    return pais;
  }

  @override
  Future<Pagina<Comentario>> comentarios(ItemVideo item, Periodo periodo) =>
      _fonte.comentarios(item, periodo);
}
