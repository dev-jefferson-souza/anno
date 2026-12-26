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

ItemVideo? _antigo(Object? v) {
  final id = pegar(v, const ['videoId']);
  final titulo = _texto(pegar(v, const ['title']));
  if (id is! String || titulo == null) return null;
  return ItemVideo(
    id: id,
    titulo: titulo,
    canal: _texto(pegar(v, const ['longBylineText'])) ??
        _texto(pegar(v, const ['shortBylineText'])) ??
        '',
    canalId: _canal(pegar(v, const ['longBylineText'])),
    capa: _capa(id),
    duracao: lerDuracao(_texto(pegar(v, const ['lengthText'])) ?? ''),
    dataTexto: _texto(pegar(v, const ['publishedTimeText'])),
    visualizacoes: lerVistas(_texto(pegar(v, const ['viewCountText'])) ?? ''),
  );
}
