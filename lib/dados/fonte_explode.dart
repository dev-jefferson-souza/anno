import 'package:youtube_explode_dart/youtube_explode_dart.dart' as yt;

import '../diagnostico.dart';
import 'filtro_ano.dart';
import 'fonte_de_videos.dart';
import 'solucionador_quickjs.dart';

class _Acesso {
  const _Acesso({
    required this.nome,
    required this.cliente,
    required this.precisaWatchPage,
  });

  final String nome;
  final yt.YoutubeApiClient cliente;
  final bool precisaWatchPage;
}

class _CacheFaixas {
  const _CacheFaixas(this.faixas, this.salvoEm);

  final Faixas faixas;
  final DateTime salvoEm;
}

typedef PedirManifesto = Future<yt.StreamManifest> Function(
  String id,
  yt.YoutubeApiClient cliente, {
  required bool precisaWatchPage,
});

class FonteExplode implements FonteDeVideos {
  FonteExplode({yt.YoutubeExplode? cliente, PedirManifesto? pedirManifesto})
      : _yt = cliente ?? yt.YoutubeExplode(jsSolver: SolucionadorQuickJs()),
        _pedirManifesto = pedirManifesto;

  final yt.YoutubeExplode _yt;
  final PedirManifesto? _pedirManifesto;
  final _datas = <String, DateTime?>{};
  final _cacheFaixas = <String, _CacheFaixas>{};
  final _emPausa = <String, DateTime>{};

  static const _alturaMaxima = 720;
  static const _audioIdeal = 140 * 1000;
  static const _validadeCache = Duration(minutes: 15);
  static const _limiteCache = 24;
  static const _duracaoPausa = Duration(minutes: 10);

  // Clientes atuais (baseados no yt-dlp):
  // 1) Sem desafio JS e sem PO Token — mais rápidos, sem baixar a watch page.
  // 2) Clientes TV com desafio JS resolvido em QuickJS embutido — reserva forte.
  static const _visionOs = yt.YoutubeApiClient(
    {
      'context': {
        'client': {
          'clientName': 'VISIONOS',
          'clientVersion': '1.02',
          'deviceMake': 'Apple',
          'deviceModel': 'RealityDevice17,1',
          'osName': 'visionOS',
          'osVersion': '26.5.23O471',
          'userAgent': 'Mozilla/5.0 (Macintosh; Intel Mac OS X 15_7_3) '
              'AppleWebKit/605.1.15 (KHTML, like Gecko) '
              'Version/26.0 Safari/605.1.15',
          'hl': 'en',
          'timeZone': 'UTC',
          'utcOffsetMinutes': 0,
        },
      },
    },
    'https://www.youtube.com/youtubei/v1/player?prettyPrint=false',
    headers: {'X-Youtube-Client-Name': '101'},
  );

  static const _iosProducer = yt.YoutubeApiClient(
    {
      'context': {
        'client': {
          'clientName': 'IOS_PRODUCER',
          'clientVersion': '0.147.945',
          'deviceMake': 'Apple',
          'deviceModel': 'iPhone16,2',
          'osName': 'iPhone',
          'osVersion': '18.3.2.22D82',
          'userAgent': 'com.google.ios.youtubeproducer/0.147.945 '
              '(iPhone16,2; U; CPU iOS 18_3_2 like Mac OS X;)',
          'hl': 'en',
          'timeZone': 'UTC',
          'utcOffsetMinutes': 0,
        },
      },
    },
    'https://www.youtube.com/youtubei/v1/player?prettyPrint=false',
    headers: {'X-Youtube-Client-Name': '92'},
  );

  static const _tvSamsung = yt.YoutubeApiClient(
    {
      'context': {
        'client': {
          'clientName': 'TVHTML5',
          'clientVersion': '5.20260707',
          'deviceMake': 'Samsung',
          'deviceModel': 'UKS9800',
          'osName': 'Tizen',
          'osVersion': '2.4.0',
          'userAgent':
              'Mozilla/5.0 (SMART-TV; Linux; Tizen 2.4.0) AppleWebKit/538.1 '
                  '(KHTML, like Gecko) Version/2.4.0 TV Safari/538.1',
          'hl': 'en',
          'gl': 'US',
          'timeZone': 'UTC',
          'utcOffsetMinutes': 0,
          'originalUrl': 'https://www.youtube.com/tv',
          'platform': 'TV',
        },
        'user': {'lockedSafetyMode': false},
        'request': {'useSsl': true},
      },
      'contentCheckOk': true,
      'racyCheckOk': true,
    },
    'https://www.youtube.com/youtubei/v1/player?prettyPrint=false',
    headers: {
      'X-Youtube-Client-Name': '7',
      'Sec-Fetch-Mode': 'navigate',
      'Content-Type': 'application/json',
      'Origin': 'https://www.youtube.com',
    },
  );

  static const _tv = yt.YoutubeApiClient(
    {
      'context': {
        'client': {
          'clientName': 'TVHTML5',
          'clientVersion': '7.20260707.07.00',
          'deviceMake': '',
          'deviceModel': '',
          'userAgent': 'Mozilla/5.0 (ChromiumStylePlatform) '
              'Cobalt/25.lts.30.1034943-gold (unlike Gecko), '
              'Unknown_TV_Unknown_0/Unknown (Unknown, Unknown)',
          'hl': 'en',
          'gl': 'US',
          'timeZone': 'UTC',
          'utcOffsetMinutes': 0,
          'originalUrl': 'https://www.youtube.com/tv',
          'platform': 'TV',
        },
        'user': {'lockedSafetyMode': false},
        'request': {'useSsl': true},
      },
      'contentCheckOk': true,
      'racyCheckOk': true,
    },
    'https://www.youtube.com/youtubei/v1/player?prettyPrint=false',
    headers: {
      'X-Youtube-Client-Name': '7',
      'Sec-Fetch-Mode': 'navigate',
      'Content-Type': 'application/json',
      'Origin': 'https://www.youtube.com',
    },
  );

  static const _acessos = <_Acesso>[
    _Acesso(nome: 'visionos', cliente: _visionOs, precisaWatchPage: false),
    _Acesso(
      nome: 'ios producer',
      cliente: _iosProducer,
      precisaWatchPage: false,
    ),
    _Acesso(nome: 'tv samsung', cliente: _tvSamsung, precisaWatchPage: true),
    _Acesso(nome: 'tv', cliente: _tv, precisaWatchPage: true),
  ];

  @override
  Future<List<ItemVideo>> buscar(String termo, Periodo periodo) async {
    final achados = await _yt.search.search(periodo.aplicarNaBusca(termo));
    final agora = DateTime.now();
    final lista = achados.where((v) => !v.isLive).toList();

    final aceitos = await Future.wait(lista.map((v) async {
      switch (periodo.decidir(v.uploadDateRaw, agora)) {
        case Decisao.dentro:
          return true;
        case Decisao.fora:
          return false;
        case Decisao.duvida:
          final data = await dataExata(v.id.value);
          return data != null && periodo.contem(data);
      }
    }));

    final itens = <ItemVideo>[
      for (var i = 0; i < lista.length; i++)
        if (aceitos[i])
          ItemVideo(
            id: lista[i].id.value,
            titulo: lista[i].title,
            canal: lista[i].author,
            capa: Uri.parse(lista[i].thumbnails.mediumResUrl),
            duracao: lista[i].duration,
            dataTexto: lista[i].uploadDateRaw,
          ),
    ];
    anotar('Busca "$termo", ${periodo.rotulo}: '
        '${lista.length} recebidos, ${itens.length} no período');
    return itens;
  }

  @override
  Future<DateTime?> dataExata(String id) async {
    if (_datas.containsKey(id)) return _datas[id];
    try {
      final v = await _yt.videos.get(id);
      return _datas[id] = v.publishDate ?? v.uploadDate;
    } catch (e) {
      anotar('Data de $id falhou: $e');
      return null;
    }
  }

  @override
  Future<Faixas> faixas(String id) async {
    final agora = DateTime.now();
    final emCache = _cacheFaixas[id];
    if (emCache != null && agora.difference(emCache.salvoEm) < _validadeCache) {
      anotar('Faixas de $id do cache (${emCache.faixas.origem})');
      return emCache.faixas;
    }

    final ordenados = _ordenarAcessos(agora);
    Object? ultimoErro;
    var recusasDeBot = 0;
    for (final acesso in ordenados) {
      final relogio = Stopwatch()..start();
      try {
        final m = _pedirManifesto != null
            ? await _pedirManifesto(
                id,
                acesso.cliente,
                precisaWatchPage: acesso.precisaWatchPage,
              )
            : await _yt.videos.streams.getManifest(
                id,
                ytClients: [acesso.cliente],
                requireWatchPage: acesso.precisaWatchPage,
              );
        final faixas = _escolher(m, acesso.nome);
        if (faixas.audio == null && faixas.junto == null) {
          throw StateError('nenhuma faixa com áudio');
        }
        _emPausa.remove(acesso.nome);
        _guardarNoCache(id, faixas, agora);
        anotar('Faixas de $id por "${acesso.nome}" em '
            '${relogio.elapsedMilliseconds} ms: '
            'áudio ${faixas.audio?.descricao ?? "não"}, '
            'vídeo ${faixas.video?.descricao ?? "não"}, '
            'junto ${faixas.junto?.descricao ?? "não"}');
        return faixas;
      } catch (e) {
        if (ehRestritoPorIdade(e)) {
          anotar('Vídeo $id restrito por idade em "${acesso.nome}" '
              '(${relogio.elapsedMilliseconds} ms)');
          throw VideoRestritoPorIdade(id);
        }
        ultimoErro = e;
        if (_devePausarCliente(e)) {
          _emPausa[acesso.nome] = DateTime.now().add(_duracaoPausa);
        }
        anotar('Acesso "${acesso.nome}" falhou em $id '
            '(${relogio.elapsedMilliseconds} ms): $e');
        if (ehVerificacaoDeBot(e)) {
          recusasDeBot++;
          // Dois clientes seguidos pedindo verificação indicam IP marcado:
          // insistir nos outros só prolonga o bloqueio.
          if (recusasDeBot >= 2) {
            throw const VerificacaoDeBot();
          }
        }
      }
    }
    if (recusasDeBot > 0) throw const VerificacaoDeBot();
    throw StateError('Nenhum acesso ao YouTube funcionou. Último erro: '
        '$ultimoErro');
  }

  /// Remove uma entrada do cache em memória caso a reprodução falhe.
  @override
  void invalidarFaixas(String id) => _cacheFaixas.remove(id);

  /// Clientes ativos vêm primeiro na ordem preferida; os que deram 403/bloqueio
  /// recente vão para o fim da fila para não atrasar os próximos vídeos.
  List<_Acesso> _ordenarAcessos(DateTime agora) {
    final ativos = <_Acesso>[];
    final pausados = <_Acesso>[];
    for (final acesso in _acessos) {
      final ate = _emPausa[acesso.nome];
      if (ate != null && ate.isAfter(agora)) {
        pausados.add(acesso);
      } else {
        _emPausa.remove(acesso.nome);
        ativos.add(acesso);
      }
    }
    return [...ativos, ...pausados];
  }

  bool _devePausarCliente(Object erro) {
    final texto = '$erro'.toLowerCase();
    return texto.contains('403') || texto.contains('not a bot');
  }

  void _guardarNoCache(String id, Faixas faixas, DateTime agora) {
    _cacheFaixas.remove(id);
    _cacheFaixas[id] = _CacheFaixas(faixas, agora);
    while (_cacheFaixas.length > _limiteCache) {
      _cacheFaixas.remove(_cacheFaixas.keys.first);
    }
  }

  Faixas _escolher(yt.StreamManifest m, String origem) {
    // Prefere faixas diretas (sem fragmentos); se não houver, cai para HLS.
    final audios = m.audioOnly.where((a) => a.fragments.isEmpty).toList()
      ..sort(
          (a, b) => a.bitrate.bitsPerSecond.compareTo(b.bitrate.bitsPerSecond));
    final cabem = audios.where((a) => a.bitrate.bitsPerSecond <= _audioIdeal);
    final yt.AudioStreamInfo? audioEscolhido = cabem.isNotEmpty
        ? cabem.last
        : (audios.isNotEmpty ? audios.first : _escolherHlsAudio(m));

    final videos = m.videoOnly
        .where((v) =>
            v.fragments.isEmpty && v.videoResolution.height <= _alturaMaxima)
        .toList()
      ..sort((a, b) {
        final porAltura =
            a.videoResolution.height.compareTo(b.videoResolution.height);
        if (porAltura != 0) return porAltura;
        // Na mesma altura, H.264 por último: é o que mais celulares aceleram.
        return _nota(a.videoCodec).compareTo(_nota(b.videoCodec));
      });
    final video = videos.isEmpty ? null : videos.last;

    // Uma faixa por altura, para o seletor de qualidade.
    final porAltura = <int, yt.VideoOnlyStreamInfo>{};
    for (final v in m.videoOnly.where((v) => v.fragments.isEmpty)) {
      final altura = v.videoResolution.height;
      final atual = porAltura[altura];
      if (altura <= 1080 &&
          (atual == null || _nota(v.videoCodec) > _nota(atual.videoCodec))) {
        porAltura[altura] = v;
      }
    }
    final alturas = porAltura.keys.toList()..sort();

    final juntos = m.muxed.toList()
      ..sort((a, b) =>
          a.videoResolution.height.compareTo(b.videoResolution.height));
    final yt.VideoStreamInfo? juntoEscolhido =
        juntos.isNotEmpty ? juntos.last : _escolherHlsJunto(m);

    return Faixas(
      origem: origem,
      audio: audioEscolhido == null
          ? null
          : Faixa(
              audioEscolhido.url,
              '${audioEscolhido.audioCodec.isEmpty ? "hls" : audioEscolhido.audioCodec} '
              '${audioEscolhido.bitrate.bitsPerSecond ~/ 1000}k',
            ),
      video: video == null
          ? null
          : Faixa(video.url, '${video.videoCodec} ${video.qualityLabel}'),
      videos: [
        for (final a in alturas)
          Faixa(porAltura[a]!.url, '${porAltura[a]!.videoCodec} ${a}p',
              altura: a),
      ],
      junto: juntoEscolhido == null
          ? null
          : Faixa(juntoEscolhido.url, juntoEscolhido.qualityLabel),
    );
  }

  yt.HlsAudioStreamInfo? _escolherHlsAudio(yt.StreamManifest m) {
    final lista = m.hls.whereType<yt.HlsAudioStreamInfo>().toList()
      ..sort(
          (a, b) => a.bitrate.bitsPerSecond.compareTo(b.bitrate.bitsPerSecond));
    if (lista.isEmpty) return null;
    final cabem = lista.where((a) => a.bitrate.bitsPerSecond <= _audioIdeal);
    return cabem.isNotEmpty ? cabem.last : lista.first;
  }

  yt.HlsMuxedStreamInfo? _escolherHlsJunto(yt.StreamManifest m) {
    final lista = m.hls
        .whereType<yt.HlsMuxedStreamInfo>()
        .where((v) => v.videoResolution.height <= _alturaMaxima)
        .toList()
      ..sort((a, b) =>
          a.videoResolution.height.compareTo(b.videoResolution.height));
    return lista.isEmpty ? null : lista.last;
  }

  int _nota(String codec) =>
      codec.startsWith('avc') ? 2 : (codec.startsWith('vp') ? 1 : 0);

  @override
  void fechar() => _yt.close();
}
