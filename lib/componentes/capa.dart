import 'package:flutter/material.dart';

import '../dados/fonte_de_videos.dart';
import '../tema/tema.dart';

/// Imagem do vídeo. Com [grande], tenta a melhor e cai para a comum.
class Capa extends StatelessWidget {
  const Capa(this.video, {super.key, this.grande = false, this.canto = 0});

  final ItemVideo video;
  final bool grande;
  final double canto;

  /// Trocado nos testes, que não têm internet.
  static ImageProvider Function(ItemVideo v, {required bool grande}) imagem =
      (v, {required grande}) => NetworkImage(grande
          ? 'https://i.ytimg.com/vi/${v.id}/maxresdefault.jpg'
          : '${v.capa}');

  @override
  Widget build(BuildContext context) {
    final fundo = ColoredBox(
        color: Cores.de(context).badge, child: const SizedBox.expand());
    Widget montar(bool boa) => Image(
          image: imagem(video, grande: boa),
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          gaplessPlayback: true,
          excludeFromSemantics: true,
          errorBuilder: (_, __, ___) => boa ? montar(false) : fundo,
          frameBuilder: (_, filho, quadro, naHora) => naHora
              ? filho
              : Stack(fit: StackFit.expand, children: [
                  fundo,
                  AnimatedOpacity(
                    opacity: quadro == null ? 0 : 1,
                    duration: const Duration(milliseconds: 260),
                    child: filho,
                  ),
                ]),
        );
    return ClipRRect(
        borderRadius: BorderRadius.circular(canto), child: montar(grande));
  }
}

/// Cor escura tirada da capa, para o reprodutor flutuante.
class TomDaCapa extends StatefulWidget {
  const TomDaCapa({super.key, required this.video, required this.builder});

  final ItemVideo video;
  final Widget Function(BuildContext context, Color tom) builder;

  @override
  State<TomDaCapa> createState() => _TomDaCapaState();
}

class _TomDaCapaState extends State<TomDaCapa> {
  static const _padrao = Color(0xFF2B2B31);
  static final _prontos = <String, Color>{};
  late Color _tom = _prontos[widget.video.id] ?? _padrao;

  @override
  void initState() {
    super.initState();
    _calcular();
  }

  @override
  void didUpdateWidget(TomDaCapa antigo) {
    super.didUpdateWidget(antigo);
    if (antigo.video.id != widget.video.id) _calcular();
  }

  Future<void> _calcular() async {
    final id = widget.video.id;
    if (!_prontos.containsKey(id)) {
      try {
        final e = await ColorScheme.fromImageProvider(
            provider: Capa.imagem(widget.video, grande: false),
            brightness: Brightness.dark);
        if (_prontos.length > 60) _prontos.clear();
        _prontos[id] = e.primaryContainer;
      } catch (_) {
        return;
      }
    }
    if (mounted && widget.video.id == id) {
      setState(() => _tom = _prontos[id] ?? _padrao);
    }
  }

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder<Color?>(
        tween: ColorTween(end: _tom),
        duration: const Duration(milliseconds: 420),
        builder: (context, cor, _) => widget.builder(context, cor ?? _tom),
      );
}
