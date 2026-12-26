import 'catalogo.dart';

typedef Json = Map<String, dynamic>;

/// Anda por um JSON sem estourar quando falta um pedaço.
Object? pegar(Object? raiz, List<Object> caminho) {
  var x = raiz;
  for (final p in caminho) {
    if (x is Map && p is String) {
      x = x[p];
    } else if (x is List && p is int && p < x.length) {
      x = x[p];
    } else {
      return null;
    }
  }
  return x;
}

Iterable<Object?> _lista(Object? x) => x is List ? x : const [];

/// Endereço da primeira leva de comentários, dentro da página do vídeo.
String? enderecoDosComentarios(Object? pagina) {
  final blocos = pegar(pagina, const [
    'contents', 'twoColumnWatchNextResults', 'results', 'results', 'contents' //
  ]);
  String? achado;
  for (final b in _lista(blocos)) {
    final secao = pegar(b, const ['itemSectionRenderer']);
    final t = pegar(secao, const [
      'contents', 0, 'continuationItemRenderer', 'continuationEndpoint',
      'continuationCommand', 'token' //
    ]);
    if (t is! String) continue;
    achado = t;
    if (pegar(secao, const ['sectionIdentifier']) == 'comment-item-section') {
      return t;
    }
  }
  return achado;
}

typedef LevaDeComentarios = ({List<Comentario> itens, String? proxima});

/// Uma leva: os comentários e o endereço da próxima.
LevaDeComentarios lerComentarios(Json resposta) =>
    _ler(resposta, respostas: false);

/// Uma leva de respostas a um comentário.
LevaDeComentarios lerRespostas(Json resposta) =>
    _ler(resposta, respostas: true);

String _texto(Object? x) => x is String ? x.trim() : '';

/// O endereço aparece direto ou dentro do botão "Mostrar mais respostas".
String? _continuacao(Object? x) {
  final c = pegar(x, const ['continuationItemRenderer']);
  final t = pegar(c, const [
        'continuationEndpoint', 'continuationCommand', 'token' //
      ]) ??
      pegar(c, const [
        'button', 'buttonRenderer', 'command', 'continuationCommand', 'token' //
      ]);
  return t is String ? t : null;
}

LevaDeComentarios _ler(Json resposta, {required bool respostas}) {
  final itens = <Comentario>[];
  final levas = [
    for (final e in _lista(resposta['onResponseReceivedEndpoints']))
      ..._lista(pegar(e, const [
            'reloadContinuationItemsCommand',
            'continuationItems'
          ]) ??
          pegar(e, const ['appendContinuationItemsAction', 'continuationItems']))
  ];

  // Onde estão as respostas de cada comentário.
  final tokens = <String, String>{};
  for (final x in levas) {
    final fio = pegar(x, const ['commentThreadRenderer']);
    final id = pegar(
        fio, const ['commentViewModel', 'commentViewModel', 'commentId']);
    final partes = pegar(
        fio, const ['replies', 'commentRepliesRenderer', 'contents']);
    final t = _lista(partes).map(_continuacao).nonNulls.firstOrNull;
    if (id is String && t != null) tokens[id] = t;
  }

  // Formato atual: o texto vem separado, em "mutations".
  final mudancas = pegar(
      resposta, const ['frameworkUpdates', 'entityBatchUpdate', 'mutations']);
  for (final m in _lista(mudancas)) {
    final c = pegar(m, const ['payload', 'commentEntityPayload']);
    final texto = pegar(c, const ['properties', 'content', 'content']);
    if (texto is! String) continue;
    final nivel = pegar(c, const ['properties', 'replyLevel']);
    if ((nivel is int && nivel > 0) != respostas) continue;
    final foto = pegar(c, const ['author', 'avatarThumbnailUrl']);
    itens.add(Comentario(
      '${pegar(c, const ['author', 'displayName']) ?? ''}',
      texto,
      '${pegar(c, const ['properties', 'publishedTime']) ?? ''}',
      curtidas: _texto(pegar(c, const ['toolbar', 'likeCountNotliked'])),
      foto: foto is String ? Uri.tryParse(foto) : null,
      doCanal: pegar(c, const ['author', 'isCreator']) == true,
      tokenDasRespostas:
          tokens[pegar(c, const ['properties', 'commentId'])],
    ));
  }

  String? proxima;
  for (final x in levas) {
    proxima = _continuacao(x) ?? proxima;
    // Formato antigo, caso ainda apareça.
    final v =
        pegar(x, const ['commentThreadRenderer', 'comment', 'commentRenderer']);
    if (v != null) {
      itens.add(Comentario(
        '${pegar(v, const ['authorText', 'simpleText']) ?? ''}',
        _lista(pegar(v, const ['contentText', 'runs']))
            .map((r) => pegar(r, const ['text']) ?? '')
            .join(),
        '${pegar(v, const ['publishedTimeText', 'runs', 0, 'text']) ?? ''}',
      ));
    }
  }
  return (itens: itens, proxima: proxima);
}
