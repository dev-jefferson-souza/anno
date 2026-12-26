import 'dart:async';
import 'dart:collection';

import 'package:youtube_explode_dart/youtube_explode_dart.dart' as yt;

import '../diagnostico.dart';
import 'catalogo.dart';
import 'filtro_ano.dart';
import 'fonte_de_videos.dart';
import 'leitor_de_comentarios.dart';
import 'textos.dart';

class CatalogoYoutube implements Catalogo {
  final _yt = yt.YoutubeExplode();

  /// Páginas já abertas. Servem a relacionados, comentários e data.
  final _paginas = <String, Future<yt.Video>>{};

  final _http = yt.YoutubeHttpClient();

  /// Os mais relevantes misturam épocas, então é preciso ler várias levas.
  static const _levasPorVez = 8;

  @override
  Future<Pagina<ItemVideo>> buscar(String termo, Periodo periodo,
      {Ordem ordem = Ordem.relevancia}) async {
    final relogio = Stopwatch()..start();
    final p = await _procurar(
        termo,
        periodo,
        switch (ordem) {
          Ordem.relevancia => yt.TypeFilters.video,
          Ordem.maisVistos => yt.SortFilters.viewCount,
          Ordem.curtos => yt.DurationFilters.short,
          Ordem.longos => yt.DurationFilters.long,
        });
    anotar('Busca "$termo", ${periodo.rotulo}: ${p.itens.length} em '
        '${relogio.elapsedMilliseconds} ms');
    return p;
  }

  /// Usa o conteúdo cru: a conversão da biblioteca derruba a busca inteira
  /// quando aparece uma live antiga ("Streamed 9y ago").
  Future<Pagina<ItemVideo>> _procurar(
      String termo, Periodo periodo, yt.SearchFilter filtro,
      {String? canalId}) async {
    final r = await _naFila(() => _yt.search
        .searchContent(periodo.aplicarNaBusca(termo), filter: filtro));
    return _pagina(r, periodo, canalId);
  }

  Pagina<ItemVideo> _pagina(
      yt.SearchList r, Periodo periodo, String? canalId) {
    final agora = DateTime.now();
    return Pagina(
      [
        for (final v in r.whereType<yt.SearchVideo>())
          if (!v.isLive &&
              (canalId == null || v.channelId == canalId) &&
              // A busca já vai com as datas exatas (before e after). Aqui só
              // sai o que com certeza está fora, sem abrir vídeo por vídeo.
              periodo.decidir(v.uploadDate, agora) != Decisao.fora)
            ItemVideo(
              id: v.id.value,
              titulo: v.title,
              canal: v.author,
              canalId: v.channelId,
              capa: Uri.parse(
                  'https://i.ytimg.com/vi/${v.id.value}/mqdefault.jpg'),
              duracao: lerDuracao(v.duration),
              dataTexto: v.uploadDate,
              visualizacoes: v.viewCount,
            ),
      ],
      r.isEmpty
          ? null
          : () async {
              final mais = await _naFila(r.nextPage);
              return mais == null || mais.isEmpty
                  ? const Pagina([])
                  : _pagina(mais, periodo, canalId);
            },
    );
  }

  // ---- Poucos pedidos por vez, para o YouTube não estranhar

  static const _aoMesmoTempo = 3;
  int _abertos = 0;
  final _espera = Queue<Completer<void>>();

  Future<T> _naFila<T>(Future<T> Function() pedido) async {
    if (_abertos >= _aoMesmoTempo) {
      final vez = Completer<void>();
      _espera.add(vez);
      await vez.future;
    } else {
      _abertos++;
    }
    try {
      return await pedido();
    } finally {
      if (_espera.isEmpty) {
        _abertos--;
      } else {
        // Passa a vaga adiante sem soltar.
        _espera.removeFirst().complete();
      }
    }
  }

  @override
  Future<List<String>> sugestoes(String inicio) =>
      _yt.search.getQuerySuggestions(inicio);

  @override
  Future<List<ItemVideo>> relacionados(ItemVideo item, Periodo periodo) async {
    // Em "só esse ano" quase todo relacionado fica em dúvida de data.
    // O recomendador completa com buscas, que filtram pela data exata.
    if (periodo.somente) return const [];
    final r = await _yt.videos.getRelatedVideos(await _abrir(item.id));
    return [
      for (final v in r ?? const <yt.Video>[])
        if (!v.isLive &&
            periodo.decidir(v.uploadDateRaw, DateTime.now()) == Decisao.dentro)
          _item(v),
    ];
  }

  @override
  Future<Pagina<ItemVideo>> canal(
      String id, String nome, Periodo periodo) async {
    // A lista do canal vem do mais novo para o mais velho, longe demais do
    // ano escolhido. Buscar pelo nome e filtrar pelo dono chega direto.
    return _procurar(nome, periodo, yt.TypeFilters.video, canalId: id);
  }

  @override
  Future<Pagina<Comentario>> comentarios(
      ItemVideo item, Periodo periodo) async {
    // O leitor da biblioteca parou no formato antigo. Este lê o atual.
    // ignore: invalid_use_of_internal_member
    final dynamic pagina = (await _abrir(item.id)).watchPage;
    final inicio = enderecoDosComentarios(pagina?.initialData?.root);
    if (inicio == null) {
      anotar('Comentários de ${item.id}: desativados ou não encontrados');
      return const Pagina([]);
    }
    return _levas(inicio, periodo);
  }

  Future<Pagina<Comentario>> _levas(String endereco, Periodo periodo) async {
    final bons = <Comentario>[];
    var lidos = 0;
    String? proxima = endereco;
    for (var i = 0; i < _levasPorVez && proxima != null; i++) {
      final leva = lerComentarios(await _http.sendContinuation('next', proxima));
      lidos += leva.itens.length;
      for (final c in leva.itens) {
        final d = periodo.decidir(c.quando, DateTime.now());
        // Comentário não tem data exata. Em "só esse ano" a dúvida entra,
        // senão nada apareceria.
        if (d == Decisao.dentro || (periodo.somente && d == Decisao.duvida)) {
          bons.add(Comentario(
              c.autor, c.texto, dataEmPortugues(c.quando) ?? c.quando));
        }
      }
      proxima = leva.proxima;
      if (bons.length >= 12) break;
    }
    anotar('Comentários: $lidos lidos, ${bons.length} do período');
    final resto = proxima;
    return Pagina(bons, resto == null ? null : () => _levas(resto, periodo));
  }

  Future<yt.Video> _abrir(String id) {
    if (_paginas.length > 12) _paginas.remove(_paginas.keys.first);
    return _paginas[id] ??= _yt.videos.get(id).then<yt.Video>((v) => v,
        onError: (Object e, StackTrace s) {
      _paginas.remove(id);
      Error.throwWithStackTrace(e, s);
    });
  }

  ItemVideo _item(yt.Video v) => ItemVideo(
        id: v.id.value,
        titulo: v.title,
        canal: v.author,
        canalId: v.channelId.value,
        capa: Uri.parse(v.thumbnails.mediumResUrl),
        duracao: v.duration,
        dataTexto: v.uploadDateRaw,
        visualizacoes: v.engagement.viewCount,
      );
}
