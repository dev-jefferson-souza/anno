import 'fonte_de_videos.dart';
import 'leitor_de_comentarios.dart';
import 'textos.dart';

Iterable<Object?> _lista(Object? x) => x is List ? x : const [];

String? _texto(Object? x) {
  if (x is String) return x;
  final direto = pegar(x, const ['simpleText']) ?? pegar(x, const ['content']);
  if (direto is String) return direto;
  final runs = _lista(pegar(x, const ['runs']));
  return runs.isEmpty ? null : runs.map((r) => pegar(r, const ['text'])).join();
}

/// Vídeos sugeridos ao lado de um vídeo. Lê o formato atual e o antigo.
List<ItemVideo> lerRelacionados(Object? pagina) {
  final blocos = pegar(pagina, const [
    'contents', 'twoColumnWatchNextResults', 'secondaryResults',
    'secondaryResults', 'results' //
  ]);
  final saida = <ItemVideo>[];
  void ler(Object? x) {
    for (final y
        in _lista(pegar(x, const ['itemSectionRenderer', 'contents']))) {
      ler(y);
    }
    final v = _novo(pegar(x, const ['lockupViewModel'])) ??
        _antigo(pegar(x, const ['compactVideoRenderer']));
    if (v != null) saida.add(v);
  }

  _lista(blocos).forEach(ler);
  return saida;
}

Uri _capa(String id) => Uri.parse('https://i.ytimg.com/vi/$id/mqdefault.jpg');

ItemVideo? _novo(Object? v) {
  final id = pegar(v, const ['contentId']);
  if (id is! String ||
      pegar(v, const ['contentType']) != 'LOCKUP_CONTENT_TYPE_VIDEO') {
    return null;
  }
  final meta = pegar(v, const ['metadata', 'lockupMetadataViewModel']);
  final titulo = _texto(pegar(meta, const ['title']));
  final partes = [
    for (final linha in _lista(pegar(
        meta, const ['metadata', 'contentMetadataViewModel', 'metadataRows'])))
      for (final p in _lista(pegar(linha, const ['metadataParts'])))
        _texto(pegar(p, const ['text'])) ?? ''
  ];
  if (titulo == null || partes.isEmpty) return null;
  Duration? duracao;
  void procurar(Object? x) {
    if (x is Map) {
      final t = x['text'];
      if (t is String) duracao ??= lerDuracao(t);
      x.values.forEach(procurar);
    } else if (x is List) {
      x.forEach(procurar);
    }
  }

  procurar(pegar(v, const ['contentImage', 'thumbnailViewModel', 'overlays']));
  return ItemVideo(
    id: id,
    titulo: titulo,
    canal: partes.first,
    canalId: _canal(meta),
    capa: _capa(id),
    duracao: duracao,
    dataTexto: partes.where((p) => dataEmPortugues(p) != null).firstOrNull,
    visualizacoes: partes.map(lerVistas).whereType<int>().firstOrNull,
  );
}

/// O id do canal fica no toque da foto dele.
String? _canal(Object? x) {
  if (x is Map) {
    final id = pegar(x, const ['browseEndpoint', 'browseId']);
    if (id is String && id.startsWith('UC')) return id;
    for (final y in x.values) {
      final r = _canal(y);
      if (r != null) return r;
    }
  } else if (x is List) {
    for (final y in x) {
      final r = _canal(y);
      if (r != null) return r;
    }
  }
  return null;
}

bool _ehAoVivo(Object? v) {
  if (v is! Map) return false;
  if (pegar(v, const ['lengthText']) != null) return false;
  for (final b in _lista(v['badges'])) {
    final estilo = pegar(b, const ['metadataBadgeRenderer', 'style']);
    final rotulo = _texto(pegar(b, const ['metadataBadgeRenderer', 'label']))
        ?.toUpperCase();
    if (estilo == 'BADGE_STYLE_TYPE_LIVE_NOW' ||
        rotulo == 'LIVE' ||
        rotulo == 'AO VIVO') {
      return true;
    }
  }
  for (final o in _lista(v['thumbnailOverlays'])) {
    final estilo =
        pegar(o, const ['thumbnailOverlayTimeStatusRenderer', 'style']);
    if (estilo == 'LIVE') return true;
  }
  return false;
}

ItemVideo? _antigo(Object? v) {
  final id = pegar(v, const ['videoId']);
  final titulo = _texto(pegar(v, const ['title']));
  if (id is! String || titulo == null) return null;
  return ItemVideo(
    id: id,
    titulo: titulo,
    canal: _texto(pegar(v, const ['longBylineText'])) ??
        _texto(pegar(v, const ['shortBylineText'])) ??
        _texto(pegar(v, const ['ownerText'])) ??
        '',
    canalId: _canal(pegar(v, const ['longBylineText'])) ??
        _canal(pegar(v, const ['ownerText'])),
    capa: _capa(id),
    duracao: lerDuracao(_texto(pegar(v, const ['lengthText'])) ?? ''),
    dataTexto: _texto(pegar(v, const ['publishedTimeText'])),
    visualizacoes: lerVistas(_texto(pegar(v, const ['viewCountText'])) ?? ''),
  );
}

/// Vídeos e próxima leva de uma busca pelo endpoint JSON `youtubei/v1/search`.
({List<ItemVideo> itens, String? proxima}) lerBusca(Object? resposta) {
  final itens = <ItemVideo>[];
  final vistos = <String>{};
  String? proxima;
  void andar(Object? x) {
    if (x is Map) {
      final vr = x['videoRenderer'];
      if (vr is Map) {
        if (!_ehAoVivo(vr)) {
          final v = _antigo(vr);
          if (v != null && vistos.add(v.id)) itens.add(v);
        }
        return;
      }
      final lv = x['lockupViewModel'];
      if (lv is Map) {
        final v = _novo(lv);
        if (v != null && vistos.add(v.id)) itens.add(v);
        return;
      }
      final t = pegar(x, const [
        'continuationItemRenderer', 'continuationEndpoint', //
        'continuationCommand', 'token'
      ]);
      if (t is String) proxima = t;
      x.values.forEach(andar);
    } else if (x is List) {
      x.forEach(andar);
    }
  }

  andar(resposta);
  return (itens: itens, proxima: proxima);
}

/// Vídeos e próxima leva de uma busca dentro de um canal.
({List<ItemVideo> itens, String? proxima}) lerBuscaNoCanal(Object? resposta) =>
    lerBusca(resposta);

/// Dono do vídeo, para quando a lista de onde ele veio não informou.
({String id, String nome})? lerDono(Object? pagina) {
  Object? dono;
  void andar(Object? x) {
    if (dono != null) return;
    if (x is Map) {
      if (x['videoOwnerRenderer'] is Map) {
        dono = x['videoOwnerRenderer'];
        return;
      }
      x.values.forEach(andar);
    } else if (x is List) {
      x.forEach(andar);
    }
  }

  andar(pegar(pagina, const ['contents']));
  final id = _canal(dono);
  final nome = _texto(pegar(dono, const ['title']));
  return id == null || nome == null ? null : (id: id, nome: nome);
}

/// País no "Sobre" de um canal.
String? lerPais(Object? x) {
  if (x is Map) {
    final sobre = x['aboutChannelViewModel'];
    if (sobre is Map) {
      final pais = sobre['country'];
      return pais is String ? pais : '';
    }
    for (final y in x.values) {
      final achado = lerPais(y);
      if (achado != null) return achado;
    }
  } else if (x is List) {
    for (final y in x) {
      final achado = lerPais(y);
      if (achado != null) return achado;
    }
  }
  return null;
}

/// Endereços do que falta carregar, na ordem em que aparecem.
List<String> lerContinuacoes(Object? x) {
  final saida = <String>{};
  void ler(Object? y) {
    if (y is Map) {
      final t = pegar(y, const ['continuationCommand', 'token']);
      if (t is String) saida.add(t);
      y.values.forEach(ler);
    } else if (y is List) {
      y.forEach(ler);
    }
  }

  ler(x);
  return saida.toList();
}

/// O que interessa da página de um vídeo.
typedef PaginaDoVideo = ({
  List<ItemVideo> relacionados,
  String? comentarios,
  ({String id, String nome})? dono,
});

PaginaDoVideo lerPaginaDoVideo(Json r) => (
      relacionados: lerRelacionados(r),
      comentarios: enderecoDosComentarios(r),
      dono: lerDono(r),
    );
