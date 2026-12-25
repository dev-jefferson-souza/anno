import 'package:youtube_explode_dart/youtube_explode_dart.dart' as yt;

import '../diagnostico.dart';
import 'filtro_ano.dart';
import 'fonte_de_videos.dart';

class FonteExplode implements FonteDeVideos {
  final _yt = yt.YoutubeExplode();
  final _datas = <String, DateTime?>{};

  static const _alturaMaxima = 720;
  static const _audioIdeal = 140 * 1000;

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
    // Do que costuma funcionar melhor para o que serve de reserva.
    // Nenhum destes exige resolver o desafio em JavaScript.
    final acessos = <String, yt.YoutubeApiClient>{
      'android sem sdk': yt.YoutubeApiClient.androidSdkless,
      'android vr': yt.YoutubeApiClient.androidVr,
      'ios': yt.YoutubeApiClient.ios,
    };
    Object? ultimoErro;
    for (final acesso in acessos.entries) {
      final relogio = Stopwatch()..start();
      try {
        final m = await _yt.videos.streams
            .getManifest(id, ytClients: [acesso.value]);
        final faixas = _escolher(m, acesso.key);
        if (faixas.audio == null && faixas.junto == null) {
          throw StateError('nenhuma faixa com áudio');
        }
        anotar('Faixas de $id por "${acesso.key}" em '
            '${relogio.elapsedMilliseconds} ms: '
            'áudio ${faixas.audio?.descricao ?? "não"}, '
            'vídeo ${faixas.video?.descricao ?? "não"}, '
            'junto ${faixas.junto?.descricao ?? "não"}');
        return faixas;
      } catch (e) {
        ultimoErro = e;
        anotar('Acesso "${acesso.key}" falhou em $id: $e');
      }
    }
    throw StateError('Nenhum acesso ao YouTube funcionou. Último erro: '
        '$ultimoErro');
  }

  Faixas _escolher(yt.StreamManifest m, String origem) {
    // Faixas em HLS vêm em pedaços e pedem outro caminho no player.
    final audios = m.audioOnly.where((a) => a.fragments.isEmpty).toList()
      ..sort((a, b) =>
          a.bitrate.bitsPerSecond.compareTo(b.bitrate.bitsPerSecond));
    final cabem =
        audios.where((a) => a.bitrate.bitsPerSecond <= _audioIdeal);
    final audio = cabem.isNotEmpty
        ? cabem.last
        : (audios.isEmpty ? null : audios.first);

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

    final juntos = m.muxed.toList()
      ..sort((a, b) =>
          a.videoResolution.height.compareTo(b.videoResolution.height));
    final junto = juntos.isEmpty ? null : juntos.last;

    return Faixas(
      origem: origem,
      audio: audio == null
          ? null
          : Faixa(audio.url,
              '${audio.audioCodec} ${audio.bitrate.bitsPerSecond ~/ 1000}k'),
      video: video == null
          ? null
          : Faixa(video.url, '${video.videoCodec} ${video.qualityLabel}'),
      junto: junto == null ? null : Faixa(junto.url, junto.qualityLabel),
    );
  }

  int _nota(String codec) =>
      codec.startsWith('avc') ? 2 : (codec.startsWith('vp') ? 1 : 0);

  @override
  void fechar() => _yt.close();
}
