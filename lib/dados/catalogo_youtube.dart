import 'dart:async';
import 'dart:collection';

import 'package:http/http.dart' as http;
import 'package:youtube_explode_dart/youtube_explode_dart.dart' as yt;

import '../diagnostico.dart';
import 'catalogo.dart';
import 'descanso.dart';
import 'filtro_ano.dart';
import 'fonte_de_videos.dart';
import 'leitor_de_comentarios.dart';
import 'leitor_de_relacionados.dart';
import 'textos.dart';

/// Pede tudo em português com cabeçalhos atuais de navegador.
///
/// Se o YouTube pedir para ir mais devagar, para de pedir por um tempo.
class _EmPortugues extends yt.YoutubeHttpClient {
  final _descanso = Descanso();
  bool get delicado => _descanso.delicado;

  static const _userAgent =
      'Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 '
      '(KHTML, like Gecko) Chrome/136.0.0.0 Safari/537.36';

  @override
  Map<String, String> get headers => {
        ...super.headers,
        'user-agent': _userAgent,
        'accept-language': 'pt-BR,pt;q=0.9,en;q=0.5',
        'origin': 'https://www.youtube.com',
      };

  @override
  Future<http.StreamedResponse> send(http.BaseRequest request) async {
    _descanso.conferir();
    try {
      final r = await super.send(request);
      if (r.statusCode == 429) throw _recusou();
      _descanso.deuCerto();
      return r;
    } on http.ClientException catch (e) {
      if (Descanso.ehRecusa('$e')) throw _recusou();
      rethrow;
    }
  }

  EmDescanso _recusou() {
    final e = _descanso.recusou();
    anotar('O YouTube pediu calma. Sem pedidos por ${e.falta.inSeconds} s');
    return e;
  }
}

class CatalogoYoutube implements Catalogo {
  final _http = _EmPortugues();
  late final _yt = yt.YoutubeExplode(httpClient: _http);

  /// Páginas já abertas. Servem a relacionados, comentários e data.
  final _paginas = <String, Future<Json>>{};

  /// Identificador de sessão devolvido pelo próprio YouTube. Reenviar evita
  /// parecer um cliente novo a cada pedido.
  String? _visitorData;

  static const _versaoWeb = '2.20260708.05.00';

  /// Os mais relevantes misturam épocas, então é preciso ler várias levas.
  static const _levasPorVez = 8;

  @override
  Future<Pagina<ItemVideo>> buscar(String termo, Periodo periodo,
      {Ordem ordem = Ordem.relevancia}) async {
    final relogio = Stopwatch()..start();
    final resposta = await _pedir({
      'query': periodo.aplicarNaBusca(termo),
      'params': _filtro(ordem),
    }, acao: 'search');
    final p = _paginaDeBusca(resposta, periodo);
    anotar('Busca "$termo", ${periodo.rotulo}: ${p.itens.length} em '
        '${relogio.elapsedMilliseconds} ms');
    return p;
  }

  @override
  Future<Pagina<ItemVideo>> continuarBusca(
      String continuacao, Periodo periodo) async {
    final resposta =
        await _pedir({'continuation': continuacao}, acao: 'search');
    return _paginaDeBusca(resposta, periodo);
  }

  static String _filtro(Ordem ordem) => switch (ordem) {
        Ordem.relevancia => 'EgIQAQ==',
        Ordem.maisVistos => 'CAMSAhAB',
        Ordem.curtos => 'EgIYAQ==',
        Ordem.longos => 'EgIYAg==',
      };

  Pagina<ItemVideo> _paginaDeBusca(Json resposta, Periodo periodo) {
    final agora = DateTime.now();
    final lido = lerBusca(resposta);
    final proxima = lido.proxima;
    return Pagina(
      [
        for (final v in lido.itens)
          // A busca já vai com as datas exatas (before e after). Aqui só
          // sai o que com certeza está fora, sem abrir vídeo por vídeo.
          if (periodo.decidir(v.dataTexto, agora) != Decisao.fora) v,
      ],
      proxima == null ? null : () => continuarBusca(proxima, periodo),
      proxima,
    );
  }

  // ---- Poucos pedidos por vez, para o YouTube não estranhar

  static const _aoMesmoTempo = 2;
  Duration get _intervalo =>
      Duration(milliseconds: _http.delicado ? 1500 : 350);
  DateTime _ultimo = DateTime(0);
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
      final cedo = _intervalo - DateTime.now().difference(_ultimo);
      _ultimo = DateTime.now().add(cedo.isNegative ? Duration.zero : cedo);
      if (!cedo.isNegative) await Future<void>.delayed(cedo);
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
    final agora = DateTime.now();
    return [
      for (final v in lerRelacionados(await _abrir(item.id)))
        if (periodo.decidir(v.dataTexto, agora) == Decisao.dentro) v,
    ];
  }

  @override
  Future<Pagina<ItemVideo>> canal(
      String id, String nome, Periodo periodo) async {
    // A lista do canal vem do mais novo para o mais velho, longe demais do
    // ano escolhido. A busca dentro do canal aceita as datas.
    final r = await _pedir({
      'browseId': id,
      'params': _buscaNoCanal,
      'query': periodo.aplicarNaBusca('').trim(),
    }, acao: 'browse');
    return _doCanal(r, id, nome, periodo);
  }

  /// Abre o canal já na aba de busca.
  static const _buscaNoCanal = 'EgZzZWFyY2jyBgQKAloA';

  Pagina<ItemVideo> _doCanal(
      Json resposta, String id, String nome, Periodo periodo) {
    final agora = DateTime.now();
    final r = lerBuscaNoCanal(resposta);
    final proxima = r.proxima;
    anotar('Canal $nome, ${periodo.rotulo}: ${r.itens.length} vídeos');
    return Pagina(
      [
        for (final v in r.itens)
          if (periodo.decidir(v.dataTexto, agora) != Decisao.fora)
            v.doCanal(id, nome),
      ],
      proxima == null
          ? null
          : () async => _doCanal(
              await _pedir({'continuation': proxima}, acao: 'browse'),
              id,
              nome,
              periodo),
      proxima,
    );
  }

  @override
  Future<({String id, String nome})?> donoDe(ItemVideo item) async =>
      lerDono(await _abrir(item.id));

  /// Abre o canal em "Sobre". O país vem num segundo pedaço.
  static const _sobreOCanal = 'EgVhYm91dPIGBAoCEgA%3D';

  @override
  Future<String> paisDoCanal(String canalId) async {
    final pagina = await _pedir({'browseId': canalId, 'params': _sobreOCanal},
        acao: 'browse');
    final direto = lerPais(pagina);
    if (direto != null) return direto;
    // Outras listas do canal também têm continuação. A do "Sobre" é a última.
    final sobre = lerContinuacoes(pagina).lastOrNull;
    if (sobre == null) return '';
    return lerPais(await _pedir({'continuation': sobre}, acao: 'browse')) ?? '';
  }

  @override
  Future<Pagina<Comentario>> comentarios(
      ItemVideo item, Periodo periodo) async {
    // O leitor da biblioteca parou no formato antigo. Este lê o atual.
    final inicio = enderecoDosComentarios(await _abrir(item.id));
    if (inicio == null) {
      anotar('Comentários de ${item.id}: desativados ou não encontrados');
      return const Pagina([]);
    }
    return _levas(inicio, periodo);
  }

  Future<Pagina<Comentario>> _levas(String endereco, Periodo periodo) async {
    final bons = <Comentario>[];
    final quase = <Comentario>[];
    var lidos = 0;
    String? proxima = endereco;
    for (var i = 0; i < _levasPorVez && proxima != null; i++) {
      final leva = lerComentarios(await _pedir({'continuation': proxima}));
      lidos += leva.itens.length;
      for (final c in leva.itens) {
        // O YouTube só diz "há 8 anos". Entra primeiro o que quase com
        // certeza é da época; o que encosta na virada só completa.
        final chance = periodo.chance(c.quando, DateTime.now());
        if (chance <= 0) continue;
        final certo = chance >= .5;
        (certo ? bons : quase).add(Comentario(
            c.autor, c.texto, dataEmPortugues(c.quando) ?? c.quando,
            incerto: !certo));
      }
      proxima = leva.proxima;
      if (bons.length >= 12) break;
    }
    anotar('Comentários: $lidos lidos, ${bons.length} do período, '
        '${quase.length} na virada');
    final resto = proxima;
    final todos = [...bons, if (bons.length < 12) ...quase.take(20)];
    return Pagina(todos, resto == null ? null : () => _levas(resto, periodo));
  }

  /// O que fica em volta do vídeo: relacionados e comentários. É bem mais
  /// leve que a página inteira.
  Future<Json> _abrir(String id) {
    if (_paginas.length > 12) _paginas.remove(_paginas.keys.first);
    return _paginas[id] ??= _pedir({'videoId': id}).then<Json>((v) => v,
        onError: (Object e, StackTrace s) {
      _paginas.remove(id);
      Error.throwWithStackTrace(e, s);
    });
  }

  Future<Json> _pedir(Json dados, {String acao = 'next'}) async {
    final resposta = await _naFila(() => _http.sendPost(
          acao,
          {
            'context': {
              'client': {
                'clientName': 'WEB',
                'clientVersion': _versaoWeb,
                'hl': 'pt',
                'gl': 'BR',
                if (_visitorData != null) 'visitorData': _visitorData,
              },
            },
            ...dados,
          },
          headers: {
            'X-Youtube-Client-Name': '1',
            'X-Youtube-Client-Version': _versaoWeb,
            if (_visitorData != null) 'X-Goog-Visitor-Id': _visitorData!,
          },
        ));
    final visitor = pegar(resposta, const ['responseContext', 'visitorData']);
    if (visitor is String && visitor.isNotEmpty) _visitorData ??= visitor;
    return resposta;
  }
}
