import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import 'catalogo.dart';
import 'filtro_ano.dart';
import 'fonte_de_videos.dart';

/// Guarda por uns dias o resultado das buscas do recomendador.
///
/// O que bombava em 2017 não muda de um dia para o outro. Assim o Início abre
/// na hora, gasta menos dados e não enche o YouTube de pedidos.
class CatalogoGuardado implements Catalogo {
  CatalogoGuardado(this._fonte, this._p, {DateTime Function()? agora})
      : _agora = agora ?? DateTime.now;

  final Catalogo _fonte;
  final SharedPreferences _p;
  final DateTime Function() _agora;

  static const _validade = Duration(days: 4);
  static const _maximo = 120;
  static const _prefixo = 'busca|';
  static const _prefixoDoPais = 'pais|';

  @override
  Future<Pagina<ItemVideo>> buscar(String termo, Periodo periodo,
      {Ordem ordem = Ordem.relevancia}) async {
    final chave = '$_prefixo${periodo.rotulo}|${ordem.name}|$termo';
    final salvo = _p.getString(chave);
    if (salvo != null) {
      final j = jsonDecode(salvo) as Map<String, Object?>;
      final quando = DateTime.fromMillisecondsSinceEpoch(j['em']! as int);
      if (_agora().difference(quando) < _validade) {
        return Pagina([
          for (final x in j['itens']! as List)
            ItemVideo.deJson((x as Map).cast<String, Object?>())
        ]);
      }
    }
    final r = await _fonte.buscar(termo, periodo, ordem: ordem);
    if (r.itens.isNotEmpty) {
      await _limpar();
      await _p.setString(
          chave,
          jsonEncode({
            'em': _agora().millisecondsSinceEpoch,
            'itens': [
              for (final v in r.itens) {...v.paraJson(), 'data': v.dataTexto}
            ],
          }));
    }
    return r;
  }

  Future<void> _limpar() async {
    final chaves = _p.getKeys().where((k) => k.startsWith(_prefixo)).toList();
    if (chaves.length < _maximo) return;
    int idade(String k) =>
        (jsonDecode(_p.getString(k)!) as Map<String, Object?>)['em']! as int;
    final porIdade = {for (final k in chaves) k: idade(k)};
    chaves.sort((a, b) => porIdade[a]!.compareTo(porIdade[b]!));
    for (final k in chaves.take(_maximo ~/ 3)) {
      await _p.remove(k);
    }
  }

  @override
  Future<List<String>> sugestoes(String inicio) => _fonte.sugestoes(inicio);

  @override
  Future<List<ItemVideo>> relacionados(ItemVideo item, Periodo periodo) =>
      _fonte.relacionados(item, periodo);

  @override
  Future<Pagina<ItemVideo>> canal(String id, String nome, Periodo periodo) =>
      _fonte.canal(id, nome, periodo);

  @override
  Future<({String id, String nome})?> donoDe(ItemVideo item) =>
      _fonte.donoDe(item);

  /// O país de um canal não muda, então fica guardado de vez.
  @override
  Future<String> paisDoCanal(String canalId) async {
    final chave = '$_prefixoDoPais$canalId';
    final salvo = _p.getString(chave);
    if (salvo != null) return salvo;
    final pais = await _fonte.paisDoCanal(canalId);
    await _p.setString(chave, pais);
    return pais;
  }

  @override
  Future<Pagina<Comentario>> comentarios(ItemVideo item, Periodo periodo) =>
      _fonte.comentarios(item, periodo);
}
