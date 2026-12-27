import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:audio_session/audio_session.dart';
import 'package:flutter/widgets.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../dados/fonte_de_videos.dart';
import '../dados/textos.dart';
import '../diagnostico.dart';
import 'energia.dart';
import 'imagem.dart';
import 'reprodutor.dart';
import 'restrito.dart';
import 'trechos.dart';

/// Junta o player com a notificação e a tela de bloqueio.
class Tocador extends BaseAudioHandler with SeekHandler implements Reprodutor {
  Tocador(this._fonte) {
    _ligarEventos();
    unawaited(_prepararSessao());
    _ciclo = AppLifecycleListener(onHide: _esconder, onShow: _mostrar);
  }

  // ignore: unused_field
  late final AppLifecycleListener _ciclo;

  /// Vídeo mudo por cima do som. Troca de qualidade sem encostar nele.
  late final Imagem _imagem = Imagem(_SomDo(this), CamadaMediaKit.new)
    ..aoEngasgar = _engasgou
    ..altura.addListener(_copiarQualidade);

  void _copiarQualidade() => qualidadeAtual.value = _imagem.altura.value;

  final FonteDeVideos _fonte;
  final player = Player(
    configuration: const PlayerConfiguration(title: 'Anno'),
  );

  /// Só para arquivos com vídeo e som juntos.
  late final _videoDoPlayer = VideoController(player);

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
  final ValueNotifier<bool> restritoPorIdade = ValueNotifier(false);
  @override
  final ValueNotifier<bool> verificacaoDeBot = ValueNotifier(false);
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
    await _imagem.mestreMudouVelocidade();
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

  /// Avisa quando um vídeo pede confirmação de idade, para sumir das listas.
  void Function(String id)? aoRestringirPorIdade;

  /// Procura outra versão pública da mesma música quando o vídeo pede idade.
  Future<ItemVideo?> Function(ItemVideo item, Set<String> ignorar)?
      buscarOutraVersao;

  final _puloDeRestrito = PuloDeRestrito();
  Set<String> _tentadosNaFaixa = <String>{};
  bool _tentouFallbackAutomatico = false;

  /// Pular o que não é música, no modo áudio.
  bool pularSemMusica = true;
  final _sponsorBlock = SponsorBlock();
  Saltos? _saltos;

  /// Corre junto com a busca do som, sem atrasar o começo.
  Future<void> _procurarTrechos(ItemVideo item, int meu) async {
    if (!pularSemMusica || !pareceMusica(item)) return;
    try {
      final t = await _sponsorBlock.semMusica(item.id);
      if (meu != _pedido || t.isEmpty) return;
      anotar('${t.length} trechos sem música em ${item.id}');
      _saltos = Saltos(t);
    } catch (e) {
      anotar('Trechos de ${item.id} falhou: $e');
    }
  }

  void _pularSemMusica(Duration p) {
    if (!pularSemMusica || modo.value != Modo.audio || carregando.value) return;
    final alvo = _saltos?.destino(p);
    if (alvo == null) return;
    final fim = player.state.duration;
    anotar('Pulou de ${p.inSeconds}s para ${alvo.inSeconds}s');
    if (fim > Duration.zero && alvo >= fim - const Duration(seconds: 2)) {
      unawaited(_acabou());
    } else {
      unawaited(seek(alvo));
    }
  }

  Faixas? _faixas;

  /// Cada pedido novo invalida o anterior, para toques rápidos não se cruzarem.
  int _pedido = 0;
  bool _pausadoPelaSessao = false;

  @override
  Future<void> tocar(ItemVideo item, List<ItemVideo> fila, {Modo? modo}) =>
      _tocarInterno(item, fila, modo: modo, limparTentados: true);

  Future<void> _tocarInterno(
    ItemVideo item,
    List<ItemVideo> fila, {
    Modo? modo,
    required bool limparTentados,
  }) async {
    _puloDeRestrito.cancelar();
    if (limparTentados) {
      _tentadosNaFaixa = {item.id};
      _tentouFallbackAutomatico = false;
    } else {
      _tentadosNaFaixa.add(item.id);
    }
    this.fila.value = List.unmodifiable(fila);
    if (modo != null) this.modo.value = modo;
    final meu = ++_pedido;
    aoTocar?.call(item);
    posicao.value = Duration.zero;
    duracao.value = item.duracao ?? Duration.zero;
    atual.value = item;
    erro.value = null;
    restritoPorIdade.value = false;
    verificacaoDeBot.value = false;
    carregando.value = true;
    _faixas = null;
    _saltos = null;
    unawaited(_procurarTrechos(item, meu));
    unawaited(_desligarImagem());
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
      // Se já se sabe que o começo é conversa, nem abre nele.
      final pula = pularSemMusica && this.modo.value == Modo.audio;
      await _abrir(meu,
          (pula ? _saltos?.destino(Duration.zero) : null) ?? Duration.zero);
    } catch (e) {
      if (meu != _pedido) return;
      if (ehRestritoPorIdade(e)) {
        await _tratarRestritoPorIdade(item, meu, e);
      } else {
        _falhar(e);
      }
    } finally {
      if (meu == _pedido) carregando.value = false;
    }
  }

  Future<void> _tratarRestritoPorIdade(
    ItemVideo item,
    int meu,
    Object e,
  ) async {
    aoRestringirPorIdade?.call(item.id);
    _tentadosNaFaixa.add(item.id);
    if (pareceMusica(item) &&
        !_tentouFallbackAutomatico &&
        buscarOutraVersao != null) {
      _tentouFallbackAutomatico = true;
      final outra = await _buscarAlternativa(item);
      if (meu != _pedido) return;
      if (outra != null) {
        anotar('Restrito por idade (${item.id}); trocando para ${outra.id}');
        await _tocarAlternativa(item, outra);
        return;
      }
    }
    if (meu != _pedido) return;
    _falhar(e, restrito: true);
    _puloDeRestrito.agendar(
      vale: () => meu == _pedido,
      pular: () => _pular(1),
    );
  }

  Future<ItemVideo?> _buscarAlternativa(ItemVideo item) async {
    final buscar = buscarOutraVersao;
    if (buscar == null) return null;
    try {
      return await buscar(item, Set.unmodifiable(_tentadosNaFaixa));
    } catch (e) {
      anotar('Outra versão de ${item.id} falhou: $e');
      return null;
    }
  }

  Future<void> _tocarAlternativa(ItemVideo original, ItemVideo outra) {
    final escolhida =
        original.musica && !outra.musica ? outra.comoMusica() : outra;
    final novaFila = substituirNaFila(fila.value, original, escolhida);
    return _tocarInterno(escolhida, novaFila, limparTentados: false);
  }

  @override
  Future<bool> tentarOutraVersao() async {
    _puloDeRestrito.cancelar();
    final v = atual.value;
    if (v == null || buscarOutraVersao == null) return false;
    final meu = ++_pedido;
    carregando.value = true;
    erro.value = null;
    restritoPorIdade.value = false;
    verificacaoDeBot.value = false;
    try {
      final outra = await _buscarAlternativa(v);
      if (meu != _pedido) return false;
      if (outra == null) {
        _falhar(VideoRestritoPorIdade(v.id), restrito: true);
        return false;
      }
      anotar('Outra versão escolhida para ${v.id}: ${outra.id}');
      await _tocarAlternativa(v, outra);
      return true;
    } catch (e) {
      if (meu == _pedido) _falhar(e, restrito: ehRestritoPorIdade(e));
      return false;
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
  void mudarProximos(List<ItemVideo> itens) =>
      fila.value = filaCom(this, itens);

  @override
  void moverNaFila(int de, int para) => fila.value = filaMovida(this, de, para);

  @override
  void tocarASeguir(ItemVideo item) {
    final agora = atual.value;
    if (agora == null || agora.id == item.id) return;
    final lista = [...fila.value]..removeWhere((v) => v.id == item.id);
    lista.insert(lista.indexWhere((v) => v.id == agora.id) + 1, item);
    fila.value = lista;
  }

  @override
  Widget imagem() => _somNaBase
      ? TelaDaImagem(_imagem)
      : Video(
          controller: _videoDoPlayer,
          fill: const Color(0xFF000000),
          controls: null,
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
    _puloDeRestrito.cancelar();
    final meu = ++_pedido;
    final onde = player.state.position;
    erro.value = null;
    restritoPorIdade.value = false;
    verificacaoDeBot.value = false;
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
    await _desligarImagem();
    if (meu != _pedido) return;
    qualidades.value = junto ? const [] : [for (final v in f.videos) v.altura];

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

  final _engasgos = <DateTime>[];

  /// Até onde a internet aguentou há pouco. Sem isto, cada vídeo começaria
  /// alto e engasgaria de novo.
  ({int altura, DateTime ate})? _aguenta;
  int get _teto {
    final a = _aguenta;
    return a != null && DateTime.now().isBefore(a.ate) ? a.altura : 720;
  }

  /// Pouca coisa adiantada no áudio, para pular música não gastar dados.
  Future<void> _folga(bool video) async {
    final n = player.platform;
    if (n is NativePlayer) {
      await n.setProperty('demuxer-max-bytes', video ? '16777216' : '2097152');
    }
  }

  /// Entra direto na qualidade certa. Até ela chegar, a capa fica no lugar e o
  /// som segue. A menor só entra se a certa falhar.
  Future<void> _ligarImagem(int meu) async {
    final f = _faixas!;
    final a =
        alturaPara(qualidades.value, qualidadeEscolhida.value, teto: _teto);
    final alvo = f.videos.where((v) => v.altura == a).firstOrNull;
    if (alvo == null) return _reabrir();
    bool vale() => meu == _pedido && modo.value == Modo.video;
    final relogio = Stopwatch()..start();
    try {
      final menor = f.videos.first;
      final entrou = await _imagem.entrar(alvo,
          reserva: menor.altura == alvo.altura ? null : menor);
      if (entrou != null) {
        anotar('Imagem em ${entrou.altura}p depois de '
            '${relogio.elapsedMilliseconds} ms');
      }
    } catch (e) {
      anotar('A imagem não entrou: $e');
      if (vale() && !_imagem.ligada && f.junto != null) {
        // Último recurso: o arquivo com tudo junto.
        qualidades.value = const [];
        _somNaBase = false;
        await _folga(true);
        await player
            .open(Media(f.junto!.url.toString(), start: player.state.position));
        qualidadeAtual.value = 360;
      }
    }
  }

  Future<void> _desligarImagem() async {
    qualidadeAtual.value = null;
    await _imagem.desligar();
  }

  @override
  Future<void> mudarQualidade(int altura) async {
    qualidadeEscolhida.value = altura;
    _engasgos.clear();
    _aguenta = null;
    if (_somNaBase && modo.value == Modo.video && _faixas != null) {
      await _ligarImagem(_pedido);
    }
  }

  /// No automático, dois engasgos em pouco tempo descem um degrau.
  void _engasgou() {
    if (qualidadeEscolhida.value != 0) return;
    final agora = DateTime.now();
    _engasgos
      ..removeWhere((t) => agora.difference(t).inSeconds > 25)
      ..add(agora);
    final em = _imagem.altura.value;
    if (_engasgos.length < 2 || em == null) return;
    _engasgos.clear();
    final menor = _faixas?.videos.where((v) => v.altura < em).lastOrNull;
    if (menor == null) return;
    anotar('Internet lenta: descendo para ${menor.altura}p');
    _aguenta = (
      altura: menor.altura,
      ate: agora.add(const Duration(minutes: 10)),
    );
    unawaited(_imagem.mostrar(menor).catchError((Object e) {
      anotar('Não desceu: $e');
      return false;
    }));
  }

  /// Com o app escondido só o som interessa. A imagem para de gastar dados.
  void _esconder() {
    if (_somNaBase) unawaited(_desligarImagem());
  }

  void _mostrar() {
    if (_somNaBase && modo.value == Modo.video && _faixas != null) {
      unawaited(_ligarImagem(_pedido));
    }
  }

  void _falhar(Object e, {bool restrito = false}) {
    restritoPorIdade.value = restrito;
    verificacaoDeBot.value = !restrito && ehVerificacaoDeBot(e);
    erro.value = '$e';
    anotar('ERRO: $e');
    _publicar();
  }

  @override
  Future<void> play() => player.play();

  @override
  Future<void> pause() {
    _puloDeRestrito.cancelar();
    return player.pause();
  }

  @override
  Future<void> seek(Duration position) async {
    await player.seek(position);
    await _imagem.mestrePulou(position);
  }

  @override
  Future<void> stop() async {
    _puloDeRestrito.cancelar();
    _pedido++;
    await _desligarImagem();
    await player.stop();
    await super.stop();
    // Fechado de vez: devolve o som para os outros apps.
    await (await AudioSession.instance).setActive(false);
  }

  @override
  Future<void> skipToNext() => _pular(1);

  @override
  Future<void> skipToPrevious() => _pular(-1);

  Future<void> _pular(int passo) async {
    _puloDeRestrito.cancelar();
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
      _energia.mudou(
          tocando: v,
          podeDormir: () => !player.state.playing && !_pausadoPelaSessao);
      unawaited(_imagem.mestreMudou());
      _publicar();
    });
    carregando.addListener(_publicar);
    player.stream.buffering.listen((_) => _publicar());
    player.stream.duration.listen((d) {
      if (d > Duration.zero) duracao.value = d;
      final m = mediaItem.value;
      if (m != null && d > Duration.zero) {
        mediaItem.add(m.copyWith(duration: d));
      }
    });
    // A tela muda uma vez por segundo. O sistema soma o tempo sozinho e só
    // recebe aviso quando erraria, como depois de um pulo.
    var ultimo = -1;
    player.stream.position.listen((p) {
      _pularSemMusica(p);
      if (p.inSeconds == ultimo) return;
      ultimo = p.inSeconds;
      posicao.value = p;
      if (_avisada.erraria(p)) _publicar();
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

  final _energia = Energia();
  final _avisada = PosicaoAvisada();

  void _publicar() {
    final s = player.state;
    _avisada.avisou(s.position, tocando: s.playing, ritmo: s.rate);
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

/// O som, visto pela imagem.
class _SomDo implements Mestre {
  const _SomDo(this._t);

  final Tocador _t;

  @override
  Future<Duration> onde() => posicaoExata(_t.player);
  @override
  bool get tocando => _t.player.state.playing;
  @override
  double get velocidade => _t.velocidade.value;
}
