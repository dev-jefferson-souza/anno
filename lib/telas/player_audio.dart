import 'dart:async';
import 'dart:math';
import 'dart:ui';

import 'package:flutter/material.dart';

import '../componentes/basicos.dart';
import '../componentes/capa.dart';
import '../componentes/movimento.dart';
import '../componentes/ritmo.dart';
import '../dados/fonte_de_videos.dart';
import '../player/reprodutor.dart';
import '../tema/tema.dart';

/// O carrossel fica menor quando a lista rola. É o mesmo, só em outra escala,
/// então nada pisca nem entra de novo.
class CapasQueEncolhem extends StatelessWidget {
  const CapasQueEncolhem(this.r, {super.key, required this.pequenas});

  final Reprodutor r;
  final bool pequenas;

  static const _pequeno = 96.0;

  @override
  Widget build(BuildContext context) {
    final lado = min(252.0, MediaQuery.sizeOf(context).height * .27);
    const sobra = 16.0;
    return TweenAnimationBuilder<double>(
      tween: Tween(end: pequenas ? _pequeno / lado : 1),
      duration: MediaQuery.disableAnimationsOf(context)
          ? Duration.zero
          : const Duration(milliseconds: 420),
      curve: Movimento.curva,
      child: CarrosselDeCapas(r, lado: lado),
      builder: (context, escala, filho) => SizedBox(
        height: (lado + sobra) * escala,
        child: OverflowBox(
          alignment: Alignment.topCenter,
          minHeight: lado + sobra,
          maxHeight: lado + sobra,
          child: Transform.scale(
              scale: escala, alignment: Alignment.topCenter, child: filho),
        ),
      ),
    );
  }
}

/// Capas da fila lado a lado. Passar o dedo troca a música.
class CarrosselDeCapas extends StatefulWidget {
  const CarrosselDeCapas(this.r, {super.key, required this.lado});

  final Reprodutor r;
  final double lado;

  @override
  State<CarrosselDeCapas> createState() => _CarrosselDeCapasState();
}

class _CarrosselDeCapasState extends State<CarrosselDeCapas> {
  PageController? _c;
  double _fracao = 0;
  Timer? _espera;

  /// O dedo está mandando: não puxar a página de volta.
  bool _arrastando = false;

  Reprodutor get r => widget.r;
  List<ItemVideo> get _fila =>
      r.fila.value.isEmpty ? [r.atual.value!] : r.fila.value;
  int get _onde => max(0, _fila.indexWhere((v) => v.id == r.atual.value?.id));

  @override
  void initState() {
    super.initState();
    r.atual.addListener(_acompanhar);
    r.fila.addListener(_acompanhar);
  }

  void _acompanhar() {
    if (!mounted) return;
    setState(() {});
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final c = _c;
      if (!mounted || _arrastando || c == null || !c.hasClients) return;
      final alvo = _onde;
      final agora = c.page?.round() ?? alvo;
      if (agora == alvo) return;
      if ((agora - alvo).abs() > 1 || MediaQuery.disableAnimationsOf(context)) {
        c.jumpToPage(alvo);
      } else {
        c.animateToPage(alvo,
            duration: const Duration(milliseconds: 420),
            curve: Movimento.curva);
      }
    });
  }

  @override
  void dispose() {
    _espera?.cancel();
    r.atual.removeListener(_acompanhar);
    r.fila.removeListener(_acompanhar);
    _c?.dispose();
    super.dispose();
  }

  void _parou() {
    _arrastando = false;
    final i = _c?.page?.round();
    if (i == null || i >= _fila.length || i == _onde) return;
    final alvo = _fila[i];
    // Passando várias de uma vez, só a última toca.
    _espera?.cancel();
    _espera = Timer(const Duration(milliseconds: 220), () {
      if (mounted && r.atual.value?.id != alvo.id) r.tocar(alvo, r.fila.value);
    });
  }

  @override
  Widget build(BuildContext context) {
    final largura = MediaQuery.sizeOf(context).width;
    final fracao = (widget.lado + 22) / largura;
    if ((fracao - _fracao).abs() > .001) {
      _fracao = fracao;
      final antigo = _c;
      _c = PageController(viewportFraction: fracao, initialPage: _onde);
      WidgetsBinding.instance.addPostFrameCallback((_) => antigo?.dispose());
    }
    final c = _c!;
    return SizedBox(
      height: widget.lado + 16,
      child: NotificationListener<ScrollNotification>(
        onNotification: (n) {
          if (n is ScrollStartNotification && n.dragDetails != null) {
            _arrastando = true;
          } else if (n is ScrollEndNotification && _arrastando) {
            _parou();
          }
          return true;
        },
        child: PageView.builder(
          key: ValueKey(_fracao),
          controller: c,
          clipBehavior: Clip.none,
          itemCount: _fila.length,
          itemBuilder: (context, i) => AnimatedBuilder(
            animation: c,
            builder: (context, filho) {
              final pagina = c.hasClients && c.position.haveDimensions
                  ? c.page!
                  : _onde.toDouble();
              final longe = min(1.0, (pagina - i).abs());
              return Center(
                child: Transform.scale(
                  scale: 1 - longe * .2,
                  child: Opacity(opacity: 1 - longe * .5, child: filho),
                ),
              );
            },
            child: _Disco(_fila[i], r, lado: widget.lado),
          ),
        ),
      ),
    );
  }
}

/// A capa cresce de leve tocando e recua na pausa.
class _Disco extends StatelessWidget {
  const _Disco(this.v, this.r, {required this.lado});

  final ItemVideo v;
  final Reprodutor r;
  final double lado;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder(
        valueListenable: r.tocando,
        builder: (context, toca, filho) => AnimatedScale(
          scale: toca ? 1 : .92,
          duration: MediaQuery.disableAnimationsOf(context)
              ? Duration.zero
              : const Duration(milliseconds: 520),
          curve: Movimento.mola,
          child: filho,
        ),
        child: Container(
          width: lado,
          height: lado,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(lado * .13),
            boxShadow: sombraDeCapa(Cores.de(context)),
          ),
          child: Capa(v, grande: true, canto: lado * .13),
        ),
      );
}

/// Fundo do player: a capa desfocada, à deriva enquanto toca.
class LuzAmbiente extends StatefulWidget {
  const LuzAmbiente(this.v, this.r, {super.key});

  final ItemVideo v;
  final Reprodutor r;

  @override
  State<LuzAmbiente> createState() => _LuzAmbienteState();
}

class _LuzAmbienteState extends State<LuzAmbiente> {
  /// Desfocar é o mais caro da tela, e seria refeito a cada quadro. Com a capa
  /// carregada, guarda o resultado como imagem e só ela se move.
  final _foto = SnapshotController();
  int _pedido = 0;

  static const _troca = Duration(milliseconds: 700);
  static const _desfoque = 46.0;

  /// O desfoque passa da borda. A foto precisa caber com ele.
  static const _sobra = _desfoque * 2.5;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // O tema muda a cor da mancha.
    Theme.of(context);
    unawaited(_refazer());
  }

  @override
  void didUpdateWidget(LuzAmbiente antigo) {
    super.didUpdateWidget(antigo);
    if (antigo.v.id != widget.v.id) unawaited(_refazer());
  }

  Future<void> _refazer() async {
    final meu = ++_pedido;
    _foto.allowSnapshotting = false;
    await precacheImage(Capa.imagem(widget.v, grande: false), context,
        onError: (_, __) {});
    // A capa surge e a anterior some. Só depois disso a cena está parada.
    await Future<void>.delayed(_troca + const Duration(milliseconds: 500));
    if (mounted && meu == _pedido) _foto.allowSnapshotting = true;
  }

  @override
  void dispose() {
    _foto.dispose();
    super.dispose();
  }

  /// Reforça a cor e mistura com branco. Com zero, não muda nada.
  static ColorFilter _lavar(double branco) {
    if (branco == 0) {
      return const ColorFilter.mode(Colors.transparent, BlendMode.dst);
    }
    const s = 2.4;
    final k = 1 - branco;
    const r = .213 * (1 - s), g = .715 * (1 - s), b = .072 * (1 - s);
    final soma = 255 * branco;
    return ColorFilter.matrix([
      k * (r + s), k * g, k * b, 0, soma, //
      k * r, k * (g + s), k * b, 0, soma, //
      k * r, k * g, k * (b + s), 0, soma, //
      0, 0, 0, 1, 0,
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final c = Cores.de(context);
    final mancha = MediaQuery(
      // Já é um borrão: a foto não precisa da resolução da tela.
      data: MediaQuery.of(context).copyWith(devicePixelRatio: 1),
      child: SnapshotWidget(
        controller: _foto,
        mode: SnapshotMode.permissive,
        child: Padding(
          padding: const EdgeInsets.all(_sobra),
          child: ColorFiltered(
            colorFilter: _lavar(c.clarear),
            child: ImageFiltered(
              imageFilter: ImageFilter.blur(
                  sigmaX: _desfoque,
                  sigmaY: _desfoque,
                  tileMode: TileMode.decal),
              child: AnimatedSwitcher(
                duration: _troca,
                child: SizedBox.expand(
                    key: ValueKey(widget.v.id), child: Capa(widget.v)),
              ),
            ),
          ),
        ),
      ),
    );
    return Positioned.fill(
      child: Stack(children: [
        Positioned(
          left: -90 - _sobra,
          right: -90 - _sobra,
          top: -90 - _sobra,
          height: 700 + _sobra * 2,
          child: Opacity(
            opacity: c.luzAmbiente,
            // Só se mexe tocando em áudio. Em vídeo, quem se mexe é o vídeo.
            child: ListenableBuilder(
              listenable:
                  Listenable.merge([widget.r.tocando, widget.r.modo]),
              child: mancha,
              builder: (context, filho) => Ritmo(
                volta: const Duration(seconds: 26),
                ligado: widget.r.tocando.value &&
                    widget.r.modo.value == Modo.audio,
                child: filho,
                builder: (context, x, filho) {
                  final a = x * 2 * pi;
                  return Transform.translate(
                    offset: Offset(sin(a) * 46, cos(a * 2) * 24 - 24),
                    child: Transform.rotate(
                      angle: sin(a) * .16,
                      child: Transform.scale(
                          scale: 1.1 + cos(a) * .1, child: filho),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  stops: const [.2, .72],
                  colors: [c.fundo.withValues(alpha: 0), c.fundo]),
            ),
          ),
        ),
      ]),
    );
  }
}

/// Aleatório, repetir, vídeo ou áudio, velocidade e timer.
class FaixaDeAcoes extends StatelessWidget {
  const FaixaDeAcoes(this.r, {super.key, required this.meio});

  final Reprodutor r;
  final Widget meio;

  @override
  Widget build(BuildContext context) {
    final c = Cores.de(context);
    return ListenableBuilder(
      listenable: Listenable.merge([r.repetir, r.velocidade, r.dormirEm]),
      builder: (context, _) {
        final rep = r.repetir.value;
        final vel = r.velocidade.value;
        final sono = r.dormirEm.value != null;
        Widget botao(IconData i, String nome, bool ligado, VoidCallback f) =>
            BotaoRedondo(
                icone: i,
                rotulo: nome,
                lado: 44,
                tamanho: 22,
                fundo: Colors.transparent,
                cor: ligado ? c.destaque : c.textoSuave,
                onTap: f);
        return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              botao(Icons.shuffle_rounded, 'Embaralhar a fila', false, () {
                r.embaralhar();
                avisar(context, 'Fila embaralhada');
              }),
              botao(
                  rep == Repetir.uma
                      ? Icons.repeat_one_rounded
                      : Icons.repeat_rounded,
                  switch (rep) {
                    Repetir.nao => 'Repetir desligado',
                    Repetir.fila => 'Repetindo a fila',
                    Repetir.uma => 'Repetindo esta',
                  },
                  rep != Repetir.nao,
                  () => r.mudarRepeticao(
                      Repetir.values[(rep.index + 1) % Repetir.values.length])),
              meio,
              Apertavel(
                onTap: () => _velocidade(context),
                rotulo: 'Velocidade ${_nome(vel)}',
                child: ExcludeSemantics(
                  child: SizedBox(
                    width: 44,
                    child: Text(_nome(vel),
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        style: Letras.botao.copyWith(
                            fontSize: 14,
                            color: vel == 1 ? c.textoSuave : c.destaque)),
                  ),
                ),
              ),
              botao(
                  sono ? Icons.bedtime_rounded : Icons.bedtime_outlined,
                  sono ? 'Timer ligado' : 'Timer para dormir',
                  sono,
                  () => _sono(context)),
            ]);
      },
    );
  }

  static String _nome(double v) =>
      '${v == v.roundToDouble() ? v.toInt() : '$v'.replaceAll('.', ',')}x';

  Future<void> _velocidade(BuildContext context) => abrirFolha<void>(
        context,
        'Velocidade',
        _Opcoes<double>(
          titulo: 'Velocidade',
          opcoes: const [.5, .75, .8, 1, 1.25, 1.5, 1.75, 2],
          nome: _nome,
          atual: r.velocidade.value,
          aoEscolher: r.mudarVelocidade,
        ),
      );

  Future<void> _sono(BuildContext context) => abrirFolha<void>(
        context,
        'Timer para dormir',
        _Opcoes<int>(
          titulo: 'Pausar daqui a',
          opcoes: [
            10, 20, 30, 45, 60, 90, 120, //
            if (r.dormirEm.value != null) 0,
          ],
          nome: (m) => m == 0 ? 'Desligar timer' : '$m min',
          atual: null,
          aoEscolher: (m) {
            r.dormir(m == 0 ? null : Duration(minutes: m));
            if (m > 0) avisar(context, 'Pausa em $m min');
          },
        ),
      );
}

class _Opcoes<T> extends StatelessWidget {
  const _Opcoes(
      {required this.titulo,
      required this.opcoes,
      required this.nome,
      required this.atual,
      required this.aoEscolher});

  final String titulo;
  final List<T> opcoes;
  final String Function(T) nome;
  final T? atual;
  final ValueChanged<T> aoEscolher;

  @override
  Widget build(BuildContext context) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 16),
                child: Text(titulo, style: Letras.folha)),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final o in opcoes)
                Etiqueta(
                    texto: nome(o),
                    ativa: o == atual,
                    onTap: () {
                      Navigator.pop(context);
                      aoEscolher(o);
                    }),
            ]),
            const SizedBox(height: 6),
          ]);
}
