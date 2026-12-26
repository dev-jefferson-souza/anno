import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:media_kit/media_kit.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../dados/fonte_de_videos.dart';
import '../diagnostico.dart';

/// Um vídeo mudo, que segue o som de outro player.
abstract interface class Camada {
  /// Com [pressa], aparece com menos vídeo guardado e desiste mais cedo.
  Future<void> preparar(Faixa f, Duration onde, {bool pressa = false});
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration onde);
  Future<void> velocidade(double v);
  Future<Duration> posicao();

  /// Parou à espera da internet.
  bool get esperando;
  Widget tela();
  Future<void> soltar();
}

/// O que a imagem precisa saber do som.
abstract interface class Mestre {
  Future<Duration> onde();
  bool get tocando;
  double get velocidade;
}

/// O que fazer com uma imagem fora de compasso.
sealed class Correcao {
  const Correcao();
}

class Nada extends Correcao {
  const Nada();
}

class Pular extends Correcao {
  const Pular();
}

/// Anda um pouco mais rápido ou devagar, sem ninguém notar.
class Ajustar extends Correcao {
  const Ajustar(this.fator);
  final double fator;
}

/// [adiantada] é positiva quando a imagem está à frente do som.
Correcao corrigir(Duration adiantada) {
  final ms = adiantada.inMilliseconds;
  if (ms.abs() <= 45) return const Nada();
  if (ms.abs() > 900) return const Pular();
  return Ajustar((1 - ms / 1000 * .5).clamp(.85, 1.15).toDouble());
}

/// Mostra o vídeo por cima do som e troca de qualidade sem pausa.
///
/// A imagem nova é aberta escondida, já à frente do ponto atual. A antiga
/// continua passando até a nova estar pronta.
class Imagem {
  Imagem(this._mestre, this._criar);

  final Mestre _mestre;
  final Camada Function() _criar;

  /// A de cima por último. São duas só durante a troca.
  final camadas = ValueNotifier<List<Camada>>(const []);
  final altura = ValueNotifier<int?>(null);

  Camada? _atual;
  Timer? _compasso;
  bool _medindo = false;
  bool _parada = false;

  /// A internet não acompanhou a imagem.
  VoidCallback? aoEngasgar;
  double _fator = 1;

  /// Muda a cada pedido, para um antigo não atropelar o novo.
  int _pedido = 0;

  static const _folga = Duration(milliseconds: 1500);
  static const _esmaecer = Duration(milliseconds: 220);

  bool get ligada => _atual != null;

  @visibleForTesting
  bool get acertando => _compasso != null;

  @visibleForTesting
  Future<Duration> som() => _mestre.onde();

  /// Entra direto em [alvo]. Só se ela falhar, e não houver imagem nenhuma,
  /// tenta a [reserva]. Devolve a que entrou, ou `null` se outro pedido passou
  /// na frente.
  Future<Faixa?> entrar(Faixa alvo, {Faixa? reserva}) async {
    final meu = _pedido + 1;
    try {
      return await mostrar(alvo, pressa: !ligada && reserva != null)
          ? alvo
          : null;
    } catch (e) {
      if (meu != _pedido) return null;
      if (ligada || reserva == null) rethrow;
      anotar('${alvo.altura}p não entrou, tentando ${reserva.altura}p: $e');
      return await mostrar(reserva) ? reserva : null;
    }
  }

  /// `false` se outro pedido passou na frente.
  Future<bool> mostrar(Faixa f, {bool pressa = false}) async {
    final meu = ++_pedido;
    if (altura.value == f.altura) return true;
    final nova = _criar();
    try {
      final inicio = await _mestre.onde();
      await nova.preparar(f, _mestre.tocando ? inicio + _folga : inicio,
          pressa: pressa);
      if (meu != _pedido) {
        await nova.soltar();
        return false;
      }
      await nova.velocidade(_mestre.velocidade);
      await _entrarNoCompasso(nova, () => meu == _pedido);
      if (meu != _pedido) {
        await nova.soltar();
        return false;
      }
    } catch (_) {
      await nova.soltar();
      rethrow;
    }
    final antiga = _atual;
    _atual = nova;
    _fator = 1;
    _parada = false;
    altura.value = f.altura;
    camadas.value = [if (antiga != null) antiga, nova];
    _marcarCompasso();
    if (antiga != null) {
      await Future<void>.delayed(_esmaecer * 1.5);
      if (camadas.value.contains(antiga)) {
        camadas.value = [
          for (final c in camadas.value)
            if (c != antiga) c
        ];
      }
      await _soltarDepois(antiga);
    }
    return true;
  }

  /// Parado não há o que acertar, então o relógio também para.
  void _marcarCompasso() {
    if (_atual == null || !_mestre.tocando) {
      _compasso?.cancel();
      _compasso = null;
      return;
    }
    _compasso ??= Timer.periodic(
      const Duration(milliseconds: 500),
      (_) => unawaited(_acertar()),
    );
  }

  /// Espera o som alcançar a imagem e solta as duas juntas.
  Future<void> _entrarNoCompasso(Camada nova, bool Function() vale) async {
    for (var tentativa = 0; tentativa < 4 && vale(); tentativa++) {
      final som = await _mestre.onde();
      if (!_mestre.tocando) {
        await nova.seek(som);
        return;
      }
      final falta = await nova.posicao() - som;
      if (falta < Duration.zero || falta > const Duration(seconds: 4)) {
        // Demorou a carregar, ou a pessoa pulou. O trecho já está baixado,
        // então avançar é rápido.
        await nova.seek(som + const Duration(milliseconds: 700));
        await Future<void>.delayed(const Duration(milliseconds: 120));
        continue;
      }
      await Future<void>.delayed(falta * (1 / _mestre.velocidade));
      if (vale() && _mestre.tocando) await nova.play();
      return;
    }
    if (vale() && _mestre.tocando) await nova.play();
  }

  Future<void> _acertar() async {
    final c = _atual;
    if (c != null && _mestre.tocando && c.esperando != _parada) {
      _parada = c.esperando;
      if (_parada) aoEngasgar?.call();
    }
    if (_medindo || c == null || !_mestre.tocando || c.esperando) return;
    _medindo = true;
    try {
      final imagem = await c.posicao();
      final som = await _mestre.onde();
      if (c != _atual) return;
      switch (corrigir(imagem - som)) {
        case Nada():
          await _aplicar(c, 1);
        case Ajustar(:final fator):
          await _aplicar(c, fator);
        case Pular():
          await c.seek(som + const Duration(milliseconds: 150));
      }
    } catch (e) {
      anotar('Acertar a imagem falhou: $e');
    } finally {
      _medindo = false;
    }
  }

  Future<void> _aplicar(Camada c, double fator) async {
    if (_fator == fator) return;
    _fator = fator;
    await c.velocidade(_mestre.velocidade * fator);
  }

  Future<void> mestreMudou() async {
    _marcarCompasso();
    final c = _atual;
    if (c == null) return;
    if (_mestre.tocando) {
      await c.play();
    } else {
      await c.pause();
      await c.seek(await _mestre.onde());
    }
  }

  Future<void> mestrePulou(Duration onde) async => _atual?.seek(onde);

  Future<void> mestreMudouVelocidade() async {
    _fator = 1;
    await _atual?.velocidade(_mestre.velocidade);
  }

  Future<void> desligar() async {
    _pedido++;
    _compasso?.cancel();
    _compasso = null;
    final saem = camadas.value;
    _atual = null;
    altura.value = null;
    camadas.value = const [];
    for (final c in saem) {
      await _soltarDepois(c);
    }
  }

  /// O widget precisa sair da árvore antes de o player morrer.
  Future<void> _soltarDepois(Camada c) async {
    await Future<void>.delayed(const Duration(milliseconds: 60));
    try {
      await c.soltar();
    } catch (e) {
      anotar('Soltar a imagem falhou: $e');
    }
  }
}

/// Desenha as camadas. A nova surge por cima da antiga.
class TelaDaImagem extends StatelessWidget {
  const TelaDaImagem(this.imagem, {super.key});

  final Imagem imagem;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: imagem.camadas,
        builder: (context, camadas, _) => Stack(
          fit: StackFit.expand,
          children: [
            for (final c in camadas)
              TweenAnimationBuilder<double>(
                key: ObjectKey(c),
                tween: Tween(begin: 0, end: 1),
                duration: Imagem._esmaecer,
                builder: (_, v, filho) => Opacity(opacity: v, child: filho),
                child: c.tela(),
              ),
          ],
        ),
      );
}

/// Quanto baixar adiantado, em bytes. É perto de um minuto em cada qualidade
/// baixa. Com o mesmo tanto da alta, a de entrada baixaria o vídeo quase todo
/// antes de ser trocada.
int reserva(int? altura) => switch (altura ?? 0) {
      > 0 && <= 144 => 1536 * 1024,
      > 0 && <= 360 => 4 * 1024 * 1024,
      _ => 12 * 1024 * 1024,
    };

/// A camada de verdade, com um player próprio.
class CamadaMediaKit implements Camada {
  final _player = Player(
    configuration: const PlayerConfiguration(
      title: 'Anno, imagem',
      bufferSize: 12 * 1024 * 1024,
    ),
  );
  late final _controle = VideoController(_player);

  @override
  bool get esperando => _player.state.buffering;

  @override
  Future<void> preparar(Faixa f, Duration onde, {bool pressa = false}) async {
    final controle = _controle;
    final nativo = _player.platform;
    if (nativo is NativePlayer) {
      await nativo.setProperty('aid', 'no');
      await nativo.setProperty('demuxer-max-bytes', '${reserva(f.altura)}');
    }
    await _player.open(Media('${f.url}', start: onde), play: false);
    await controle.waitUntilFirstFrameRendered
        .timeout(Duration(seconds: pressa ? 8 : 15));
    // Alguns segundos guardados, para não engasgar logo depois de aparecer.
    final minimo = pressa ? const Duration(seconds: 1) : _minimo;
    for (var i = 0; i < 80; i++) {
      final s = _player.state;
      final guardado = s.buffer - s.position;
      final noFim =
          s.duration > Duration.zero && s.duration - s.buffer < minimo;
      if (guardado >= minimo || noFim) break;
      await Future<void>.delayed(const Duration(milliseconds: 100));
    }
  }

  static const _minimo = Duration(seconds: 3);

  @override
  Future<void> play() => _player.play();
  @override
  Future<void> pause() => _player.pause();
  @override
  Future<void> seek(Duration onde) => _player.seek(onde);
  @override
  Future<void> velocidade(double v) => _player.setRate(v);

  @override
  Future<Duration> posicao() => posicaoExata(_player);

  @override
  Widget tela() => Video(
        controller: _controle,
        fill: const Color(0xFF000000),
        controls: null,
        pauseUponEnteringBackgroundMode: false,
      );

  @override
  Future<void> soltar() => _player.dispose();
}

/// Pergunta direto ao player. O valor guardado pode estar atrasado.
Future<Duration> posicaoExata(Player p) async {
  final nativo = p.platform;
  if (nativo is NativePlayer) {
    final s = double.tryParse(await nativo.getProperty('time-pos'));
    if (s != null) return Duration(microseconds: (s * 1e6).round());
  }
  return p.state.position;
}
