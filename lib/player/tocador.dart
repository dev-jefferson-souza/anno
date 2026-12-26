import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/widgets.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../dados/fonte_de_videos.dart';
import '../diagnostico.dart';
import 'reprodutor.dart';

/// Junta o player com a notificação e a tela de bloqueio.
class Tocador extends BaseAudioHandler
    with SeekHandler
    implements Reprodutor {
  Tocador(this._fonte) {
    _ligarEventos();
    unawaited(_prepararSessao());
  }

  final FonteDeVideos _fonte;
  final player = Player(
    configuration: const PlayerConfiguration(title: 'Anno'),
  );
  late final imagemDoPlayer = VideoController(player);

  @override
  final ValueNotifier<Modo> modo = ValueNotifier(Modo.audio);
  @override
  final ValueNotifier<ItemVideo?> atual = ValueNotifier(null);
  @override
  final ValueNotifier<List<ItemVideo>> fila = ValueNotifier(const []);
  @override
  final ValueNotifier<bool> carregando = ValueNotifier(false);
  @override
  final ValueNotifier<String?> erro = ValueNotifier(null);
  @override
  final ValueNotifier<bool> tocando = ValueNotifier(false);
  @override
  final ValueNotifier<Duration> posicao = ValueNotifier(Duration.zero);
  @override
  final ValueNotifier<Duration> duracao = ValueNotifier(Duration.zero);

  @override
  final ValueNotifier<Repetir> repetir = ValueNotifier(Repetir.nao);
  @override
  final ValueNotifier<double> velocidade = ValueNotifier(1);
  @override
  final ValueNotifier<DateTime?> dormirEm = ValueNotifier(null);
  Timer? _sono;

  @override
  void embaralhar() {
    final i = fila.value.indexWhere((v) => v.id == atual.value?.id);
    if (i < 0) return;
    fila.value = [
      ...fila.value.take(i + 1),
      ...fila.value.skip(i + 1).toList()..shuffle(),
    ];
  }

  @override
  void mudarRepeticao(Repetir r) => repetir.value = r;

  @override
  Future<void> mudarVelocidade(double v) async {
    velocidade.value = v;
    await player.setRate(v);
    _publicar();
  }

  @override
  void dormir(Duration? daquiA) {
    _sono?.cancel();
    dormirEm.value = daquiA == null ? null : DateTime.now().add(daquiA);
    if (daquiA == null) return;
    _sono = Timer(daquiA, () {
      dormirEm.value = null;
      pause();
    });
  }

  /// Avisa quando algo novo começa, para o histórico.
  void Function(ItemVideo item)? aoTocar;

  Faixas? _faixas;

  /// Cada pedido novo invalida o anterior, para toques rápidos não se cruzarem.
  int _pedido = 0;
  bool _pausadoPelaSessao = false;

  @override
  Future<void> tocar(ItemVideo item, List<ItemVideo> fila, {Modo? modo}) async {
    this.fila.value = List.unmodifiable(fila);
    if (modo != null) this.modo.value = modo;
    final meu = ++_pedido;
    aoTocar?.call(item);
    posicao.value = Duration.zero;
    duracao.value = item.duracao ?? Duration.zero;
    atual.value = item;
    erro.value = null;
    carregando.value = true;
    _faixas = null;
    mediaItem.add(MediaItem(
      id: item.id,
      title: item.titulo,
      artist: item.canal,
      artUri: item.capa,
      duration: item.duracao,
    ));
    try {
      await player.stop();
      final f = await _fonte.faixas(item.id);
      if (meu != _pedido) return;
      _faixas = f;
      await _abrir(meu, Duration.zero);
    } catch (e) {
      if (meu == _pedido) _falhar(e);
    } finally {
      if (meu == _pedido) carregando.value = false;
    }
  }

  @override
  void completarFila(List<ItemVideo> itens) {
    final ids = {for (final v in fila.value) v.id};
    final novos = [
      for (final v in itens)
        if (ids.add(v.id)) v
    ];
    if (novos.isNotEmpty) fila.value = [...fila.value, ...novos];
  }

  @override
  void tocarASeguir(ItemVideo item) {
    final agora = atual.value;
    if (agora == null || agora.id == item.id) return;
    final lista = [...fila.value]..removeWhere((v) => v.id == item.id);
    lista.insert(lista.indexWhere((v) => v.id == agora.id) + 1, item);
    fila.value = lista;
  }

  @override
  Widget imagem({bool comControles = false}) => Video(
        controller: imagemDoPlayer,
        fill: const Color(0xFF000000),
        controls: comControles ? AdaptiveVideoControls : NoVideoControls,
        pauseUponEnteringBackgroundMode: false,
      );

  @override
  Future<void> trocarModo(Modo novo) async {
    if (modo.value == novo) return;
    modo.value = novo;
    if (_faixas == null) return;
    final meu = ++_pedido;
    final onde = player.state.position;
    carregando.value = true;
    try {
      await _abrir(meu, onde);
    } catch (e) {
      if (meu == _pedido) _falhar(e);
    } finally {
      if (meu == _pedido) carregando.value = false;
    }
  }

  Future<void> _abrir(int meu, Duration onde) async {
    final f = _faixas!;
    final querVideo = modo.value == Modo.video;
    final separado = querVideo && f.video != null && f.audio != null;
    final principal =
        separado ? f.video! : (querVideo ? f.junto ?? f.audio! : f.audio ?? f.junto!);

    // Pouca coisa adiantada no áudio, para pular música não gastar dados.
    final nativo = player.platform;
    if (nativo is NativePlayer) {
      await nativo.setProperty(
          'demuxer-max-bytes', querVideo ? '16777216' : '2097152');
    }

    await (await AudioSession.instance).setActive(true);
    await player.open(
      Media(principal.url.toString(), start: onde),
      play: !separado,
    );
    if (meu != _pedido) return;
    if (separado) {
      await player.setAudioTrack(AudioTrack.uri(f.audio!.url.toString()));
      if (meu != _pedido) return;
      await player.play();
    }
    anotar('Tocando ${querVideo ? "vídeo" : "áudio"}: '
        '${principal.descricao}${separado ? " + ${f.audio!.descricao}" : ""}'
        ', a partir de ${onde.inSeconds}s');
  }

  void _falhar(Object e) {
    erro.value = '$e';
    anotar('ERRO: $e');
    _publicar();
  }

  @override
  Future<void> play() => player.play();

  @override
  Future<void> pause() => player.pause();

  @override
  Future<void> seek(Duration position) => player.seek(position);

  @override
  Future<void> stop() async {
    _pedido++;
    await player.stop();
    await super.stop();
  }

  @override
  Future<void> skipToNext() => _pular(1);

  @override
  Future<void> skipToPrevious() => _pular(-1);

  Future<void> _pular(int passo) async {
    final lista = fila.value;
    final i = lista.indexWhere((v) => v.id == atual.value?.id);
    // Voltar no meio da faixa recomeça, como nos outros players.
    if (passo < 0 && (i <= 0 || player.state.position.inSeconds > 4)) {
      return seek(Duration.zero);
    }
    final alvo = i + passo;
    if (i < 0 || alvo >= lista.length) return;
    await tocar(lista[alvo], lista);
  }

  Future<void> _acabou() async {
    final lista = fila.value;
    final v = atual.value;
    if (v == null) return;
    final ultimo = lista.isEmpty || lista.last.id == v.id;
    if (repetir.value == Repetir.uma ||
        (repetir.value == Repetir.fila && ultimo && lista.length < 2)) {
      await seek(Duration.zero);
      await play();
    } else if (repetir.value == Repetir.fila && ultimo) {
      await tocar(lista.first, lista);
    } else {
      await _pular(1);
    }
  }

  Future<void> _prepararSessao() async {
    final s = await AudioSession.instance;
    await s.configure(const AudioSessionConfiguration.music());
    s.becomingNoisyEventStream.listen((_) => pause());
    s.interruptionEventStream.listen((e) {
      if (e.begin) {
        if (e.type == AudioInterruptionType.duck) {
          player.setVolume(40);
        } else if (player.state.playing) {
          _pausadoPelaSessao = true;
          pause();
        }
      } else {
        player.setVolume(100);
        if (_pausadoPelaSessao && e.type != AudioInterruptionType.unknown) {
          play();
        }
        _pausadoPelaSessao = false;
      }
    });
  }

  void _ligarEventos() {
    player.stream.playing.listen((v) {
      tocando.value = v;
      _publicar();
    });
    player.stream.buffering.listen((_) => _publicar());
    player.stream.duration.listen((d) {
      if (d > Duration.zero) duracao.value = d;
      final m = mediaItem.value;
      if (m != null && d > Duration.zero) {
        mediaItem.add(m.copyWith(duration: d));
      }
    });
    // Um aviso por segundo basta: o sistema calcula o resto.
    var ultimo = -1;
    player.stream.position.listen((p) {
      if (p.inSeconds == ultimo) return;
      ultimo = p.inSeconds;
      posicao.value = p;
      _publicar();
    });
    player.stream.completed.listen((fim) {
      if (fim) _acabou();
    });
    player.stream.error.listen((e) {
      anotar('Player: $e');
      final id = atual.value?.id;
      if (id != null) _fonte.invalidarFaixas(id);
    });
  }

  void _publicar() {
    final s = player.state;
    playbackState.add(PlaybackState(
      controls: [
        MediaControl.skipToPrevious,
        if (s.playing) MediaControl.pause else MediaControl.play,
        MediaControl.skipToNext,
      ],
      systemActions: const {MediaAction.seek},
      androidCompactActionIndices: const [0, 1, 2],
      processingState: carregando.value
          ? AudioProcessingState.loading
          : s.buffering
              ? AudioProcessingState.buffering
              : AudioProcessingState.ready,
      playing: s.playing,
      updatePosition: s.position,
      bufferedPosition: s.buffer,
      speed: s.rate,
    ));
  }
}
