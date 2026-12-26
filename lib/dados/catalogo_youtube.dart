import 'package:youtube_explode_dart/youtube_explode_dart.dart' as yt;

import '../diagnostico.dart';
import 'catalogo.dart';
import 'filtro_ano.dart';
import 'fonte_de_videos.dart';
import 'textos.dart';

class CatalogoYoutube implements Catalogo {
  final _yt = yt.YoutubeExplode();

  /// Páginas já abertas. Servem a relacionados, comentários e data.
  final _paginas = <String, Future<yt.Video>>{};

  static const _paginasDeComentario = 5;

  @override
  Future<Pagina<ItemVideo>> buscar(String termo, Periodo periodo,
      {Ordem ordem = Ordem.relevancia}) async {
    final relogio = Stopwatch()..start();
    final r = await _yt.search.search(
      periodo.aplicarNaBusca(termo),
      filter: switch (ordem) {
        Ordem.relevancia => yt.TypeFilters.video,
        Ordem.maisVistos => yt.SortFilters.viewCount,
        Ordem.curtos => yt.DurationFilters.short,
        Ordem.longos => yt.DurationFilters.long,
      },
    );
    final p = _pagina(r, periodo);
    anotar('Busca "$termo", ${periodo.rotulo}: ${p.itens.length} em '
        '${relogio.elapsedMilliseconds} ms');
    return p;
  }

  Pagina<ItemVideo> _pagina(yt.VideoSearchList r, Periodo periodo,
          {bool Function(yt.Video)? manter}) =>
      Pagina(
        [
          for (final v in r)
            if (!v.isLive &&
                (manter?.call(v) ?? true) &&
                // A busca já vai com as datas exatas (before e after). Aqui só
                // sai o que com certeza está fora, sem abrir vídeo por vídeo.
                periodo.decidir(v.uploadDateRaw, DateTime.now()) !=
                    Decisao.fora)
              _item(v),
        ],
        r.isEmpty
            ? null
            : () async {
                final mais = await r.nextPage();
                return mais == null || mais.isEmpty
                    ? const Pagina([])
                    : _pagina(mais, periodo, manter: manter);
              },
      );

  @override
  Future<List<String>> sugestoes(String inicio) =>
      _yt.search.getQuerySuggestions(inicio);

  @override
  Future<List<ItemVideo>> relacionados(ItemVideo item, Periodo periodo) async {
    final achados = <String, ItemVideo>{};
    void juntar(Iterable<ItemVideo> lista) {
      for (final v in lista) {
        if (v.id != item.id) {
          achados.putIfAbsent(
              v.id, () => item.musica && pareceMusica(v) ? v.comoMusica() : v);
        }
      }
    }

    // Em "só esse ano" quase todo relacionado fica em dúvida. A busca, que
    // filtra pela data exata, resolve melhor.
    if (!periodo.somente) {
      try {
        final r = await _yt.videos.getRelatedVideos(await _abrir(item.id));
        juntar([
          for (final v in r ?? const <yt.Video>[])
            if (!v.isLive &&
                periodo.decidir(v.uploadDateRaw, DateTime.now()) ==
                    Decisao.dentro)
              _item(v),
        ]);
      } catch (e) {
        anotar('Relacionados de ${item.id} falhou: $e');
      }
    }
    if (achados.length < 8) {
      juntar((await buscar(_assunto(item), periodo)).itens);
    }
    return achados.values.toList();
  }

  /// Em "Artista - Faixa" busca o artista. No resto, o próprio canal.
  String _assunto(ItemVideo v) {
    final corte = v.titulo.indexOf(' - ');
    if (pareceMusica(v) && corte > 1) return v.titulo.substring(0, corte);
    return v.canal.replaceAll(RegExp(r' - Topic$|VEVO$'), '');
  }

  @override
  Future<Pagina<ItemVideo>> canal(
      String id, String nome, Periodo periodo) async {
    // A lista do canal vem do mais novo para o mais velho, longe demais do
    // ano escolhido. Buscar pelo nome e filtrar pelo dono chega direto.
    final r = await _yt.search.search(periodo.aplicarNaBusca(nome));
    return _pagina(r, periodo, manter: (v) => v.channelId.value == id);
  }

  @override
  Future<Pagina<Comentario>> comentarios(
      ItemVideo item, Periodo periodo) async {
    final primeira =
        await _yt.videos.comments.getComments(await _abrir(item.id));
    return _lerComentarios(primeira, periodo);
  }

  Future<Pagina<Comentario>> _lerComentarios(
      yt.CommentsList? lista, Periodo periodo) async {
    final bons = <Comentario>[];
    var atual = lista;
    for (var i = 0; i < _paginasDeComentario && atual != null; i++) {
      for (final c in atual) {
        final d = periodo.decidir(c.publishedTime, DateTime.now());
        // Comentário não tem data exata. Em "só esse ano" a dúvida entra,
        // senão nada apareceria.
        if (d == Decisao.dentro || (periodo.somente && d == Decisao.duvida)) {
          bons.add(Comentario(
              c.author, c.text, dataEmPortugues(c.publishedTime) ?? ''));
        }
      }
      if (bons.length >= 15) break;
      atual = await atual.nextPage();
    }
    final resto = atual;
    return Pagina(
      bons,
      resto == null
          ? null
          : () async => _lerComentarios(await resto.nextPage(), periodo),
    );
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
      );
}
