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
    _ciclo = AppLifecycleListener(onHide: _esconder, onShow: _mostrar);
  }

  // ignore: unused_field
  late final AppLifecycleListener _ciclo;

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
  final ValueNotifier<List<int>> qualidades = ValueNotifier(const []);
  @override
  final ValueNotifier<int?> qualidadeAtual = ValueNotifier(null);
  @override
  final ValueNotifier<int> qualidadeEscolhida = ValueNotifier(0);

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
    _geracao++;
    _imagemId = null;
    qualidadeAtual.value = null;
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
    final f = _faixas;
    if (f == null) return;
    // O som é sempre a base. A imagem entra e sai por cima, sem interromper.
    if (_somNaBase) {
      if (novo == Modo.video) {
        unawaited(_ligarImagem(_pedido));
      } else {
        unawaited(_desligarImagem());
      }
      return;
    }
    await _reabrir();
  }

  Future<void> _reabrir() async {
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
    // Sem faixa só de som, ou sem imagem separada, toca o arquivo junto.
    final junto = f.audio == null || (querVideo && f.videos.isEmpty);
    final principal = junto ? (f.junto ?? f.audio!) : f.audio!;
    _somNaBase = !junto;
    _geracao++;
    _imagemId = null;
    qualidadeAtual.value = null;
    qualidades.value =
        junto ? const [] : [for (final v in f.videos) v.altura];

    await _folga(junto && querVideo);
    await (await AudioSession.instance).setActive(true);
    await player.open(Media(principal.url.toString(), start: onde));
    if (velocidade.value != 1) await player.setRate(velocidade.value);
    if (meu != _pedido) return;
    anotar('Tocando ${principal.descricao}, a partir de ${onde.inSeconds}s');
    if (junto) {
      if (querVideo) qualidadeAtual.value = 360;
    } else if (querVideo) {
      unawaited(_ligarImagem(meu));
    }
  }

  // ---- Imagem por cima do som

  bool _somNaBase = false;

  /// Muda a cada troca de imagem, para uma ordem velha não atropelar a nova.
  int _geracao = 0;
  String? _imagemId;
  final _engasgos = <DateTime>[];

  NativePlayer? get _nativo {
    final p = player.platform;
    return p is NativePlayer ? p : null;
  }

  /// Pouca coisa adiantada no áudio, para pular música não gastar dados.
  Future<void> _folga(bool video) async => _nativo?.setProperty(
      'demuxer-max-bytes', video ? '16777216' : '2097152');

  Faixa? _faixaPara(int teto) {
    final f = _faixas!;
    final a =
        alturaPara(qualidades.value, qualidadeEscolhida.value, teto: teto);
    return f.videos.where((v) => v.altura == a).firstOrNull;
  }

  /// Entra na menor qualidade, que abre quase na hora, e depois sobe.
  Future<void> _ligarImagem(int meu) async {
    final g = ++_geracao;
    final f = _faixas!;
    final alvo = _faixaPara(720);
    if (alvo == null) return _reabrir();
    bool vale() => meu == _pedido && g == _geracao && modo.value == Modo.video;
    final relogio = Stopwatch()..start();
    try {
      await _folga(true);
      final primeira = f.videos.first;
      if (_imagemId == null && primeira.altura != alvo.altura) {
        await _porImagem(primeira, vale);
        anotar('Imagem em ${primeira.altura}p depois de '
            '${relogio.elapsedMilliseconds} ms');
        await Future<void>.delayed(const Duration(milliseconds: 900));
      }
      if (!vale()) return;
      await _porImagem(alvo, vale);
      anotar('Imagem em ${alvo.altura}p depois de '
          '${relogio.elapsedMilliseconds} ms');
    } catch (e) {
      anotar('A imagem não entrou: $e');
      if (vale() && _imagemId == null && f.junto != null) {
        // Último recurso: o arquivo com tudo junto.
        qualidades.value = const [];
        _somNaBase = false;
        await player.open(
            Media(f.junto!.url.toString(), start: player.state.position));
        qualidadeAtual.value = 360;
      }
    }
  }

  Future<void> _porImagem(Faixa f, bool Function() vale) async {
    final n = _nativo;
    if (n == null || !vale() || qualidadeAtual.value == f.altura) return;
    final antiga = _imagemId;
    // A nova é aberta antes de sair a antiga, então a tela não apaga.
    await n
        .command(['video-add', '${f.url}', 'select'])
        .timeout(const Duration(seconds: 12));
    String? nova;
    for (var i = 0; i < 40; i++) {
      final id = await n.getProperty('vid');
      if (id != 'no' && id != 'auto' && id.isNotEmpty && id != antiga) {
        nova = id;
        break;
      }
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
    if (nova == null) throw StateError('faixa ${f.altura}p não abriu');
    if (antiga != null) await n.command(['video-remove', antiga]);
    if (!vale()) {
      await n.command(['video-remove', nova]);
      return;
    }
    _imagemId = nova;
    qualidadeAtual.value = f.altura;
  }

  Future<void> _desligarImagem() async {
    _geracao++;
    final id = _imagemId;
    _imagemId = null;
    qualidadeAtual.value = null;
    try {
      await _nativo?.setProperty('vid', 'no');
      if (id != null) await _nativo?.command(['video-remove', id]);
      await _folga(false);
    } catch (e) {
      anotar('Desligar a imagem falhou: $e');
    }
  }

  @override
  Future<void> mudarQualidade(int altura) async {
    qualidadeEscolhida.value = altura;
    _engasgos.clear();
    if (_somNaBase && modo.value == Modo.video && _faixas != null) {
      await _ligarImagem(_pedido);
    }
  }

  /// No automático, dois engasgos seguidos descem um degrau.
  void _engasgou() {
    if (modo.value != Modo.video || qualidadeEscolhida.value != 0) return;
    final agora = DateTime.now();
    _engasgos
      ..removeWhere((t) => agora.difference(t).inSeconds > 25)
      ..add(agora);
    final em = qualidadeAtual.value;
    if (_engasgos.length < 2 || em == null || !_somNaBase) return;
    _engasgos.clear();
    final menor = _faixas?.videos.where((v) => v.altura < em).lastOrNull;
    if (menor == null) return;
    final g = ++_geracao;
    final meu = _pedido;
    anotar('Internet lenta: descendo para ${menor.altura}p');
    unawaited(_porImagem(menor,
            () => meu == _pedido && g == _geracao && modo.value == Modo.video)
        .catchError((Object e) => anotar('Não desceu: $e')));
  }

  /// Com o app escondido só o som interessa. A imagem para de gastar dados.
  void _esconder() {
    if (_imagemId != null) unawaited(_nativo?.setProperty('vid', 'no'));
  }

  void _mostrar() {
    final id = _imagemId;
    if (id != null) unawaited(_nativo?.setProperty('vid', id));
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
    player.stream.buffering.listen((v) {
      if (v && player.state.playing && player.state.position.inSeconds > 3) {
        _engasgou();
      }
      _publicar();
    });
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
