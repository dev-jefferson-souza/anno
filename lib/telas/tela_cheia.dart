import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../componentes/basicos.dart';
import '../componentes/dock.dart';
import '../dados/fonte_de_videos.dart';
import '../estado/anno.dart';
import '../player/reprodutor.dart';
import '../tema/tema.dart';
import 'player.dart';
import 'playlists.dart';

/// Vídeo deitado. Um toque mostra os controles, que somem sozinhos.
class TelaCheia extends StatefulWidget {
  const TelaCheia(this.r, {super.key});

  final Reprodutor r;

  @override
  State<TelaCheia> createState() => _TelaCheiaState();
}

class _TelaCheiaState extends State<TelaCheia> {
  bool _visiveis = true;
  Timer? _some;

  @override
  void initState() {
    super.initState();
    unawaited(SystemChrome.setPreferredOrientations(
        [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]));
    unawaited(
        SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky));
    _agendar();
  }

  void _agendar() {
    _some?.cancel();
    _some = Timer(const Duration(seconds: 3), _esconder);
  }

  void _esconder() {
    if (!mounted) return;
    if (!(ModalRoute.of(context)?.isCurrent ?? true)) {
      // Com uma folha por cima, espera ela fechar e conta de novo.
      _some = Timer.periodic(const Duration(milliseconds: 400), (_) {
        if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) _agendar();
      });
      return;
    }
    if (widget.r.tocando.value) setState(() => _visiveis = false);
  }

  @override
  void dispose() {
    _some?.cancel();
    unawaited(SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge));
    unawaited(
        SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final r = widget.r;
    return Theme(
      // Sobre o vídeo, sempre escuro.
      data: montarTema(Brightness.dark),
      child: Material(
        color: Colors.black,
        child: Stack(fit: StackFit.expand, children: [
          r.imagem(),
          Semantics(
            button: true,
            label: _visiveis ? 'Esconder controles' : 'Mostrar controles',
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                setState(() => _visiveis = !_visiveis);
                if (_visiveis) _agendar();
              },
            ),
          ),
          IgnorePointer(
            ignoring: !_visiveis,
            child: AnimatedOpacity(
              opacity: _visiveis ? 1 : 0,
              duration: const Duration(milliseconds: 220),
              child: Listener(
                onPointerDown: (_) => _agendar(),
                child: _controles(r),
              ),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _controles(Reprodutor r) => Stack(children: [
        const Positioned.fill(
            child: IgnorePointer(
                child: DecoratedBox(
                    decoration: BoxDecoration(
                        gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            stops: [
              0,
              .35,
              .6,
              1
            ],
                            colors: [
              Color(0xA6000000),
              Color(0x00000000),
              Color(0x00000000),
              Color(0xCC000000),
            ]))))),
        SafeArea(
          minimum: const EdgeInsets.fromLTRB(44, 20, 44, 32),
          child: Column(children: [
            ValueListenableBuilder(
              valueListenable: r.atual,
              builder: (context, v, _) =>
                  v == null ? const SizedBox(height: 48) : _topo(context, v),
            ),
            const Spacer(),
            Row(mainAxisAlignment: MainAxisAlignment.center, children: [
              _pular(Icons.skip_previous_rounded, 'Anterior', r.skipToPrevious),
              const SizedBox(width: 34),
              const BotaoTocar(lado: 72, tamanho: 60),
              const SizedBox(width: 34),
              _pular(Icons.skip_next_rounded, 'Próximo', r.skipToNext),
            ]),
            const Spacer(),
            Row(children: [
              SeletorDeQualidade(r),
              const Spacer(),
              BotaoRedondo(
                  icone: Icons.fullscreen_exit_rounded,
                  rotulo: 'Sair da tela cheia',
                  tamanho: 30,
                  fundo: Colors.transparent,
                  cor: Colors.white,
                  onTap: () => Navigator.pop(context)),
            ]),
            const SizedBox(height: 4),
            Progresso(r, Cores.escuro),
          ]),
        ),
      ]);

  Widget _topo(BuildContext context, ItemVideo v) {
    final b = Anno.de(context).biblioteca;
    return Row(children: [
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(v.titulo,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Letras.item.copyWith(color: Colors.white)),
          Text(v.canal,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Letras.detalhe.copyWith(color: Cores.escuro.textoSuave)),
        ]),
      ),
      const SizedBox(width: 14),
      BotaoRedondo(
          icone: Icons.playlist_add_rounded,
          rotulo: 'Adicionar à playlist',
          tamanho: 28,
          fundo: Colors.transparent,
          cor: Colors.white,
          onTap: () => unawaited(adicionarAPlaylist(context, v))),
      ListenableBuilder(
        listenable: b,
        builder: (context, _) {
          final f = b.ehFavorito(v.id);
          return BotaoRedondo(
              icone: f ? Icons.favorite_rounded : Icons.favorite_border_rounded,
              rotulo: f ? 'Tirar dos favoritos' : 'Favoritar',
              tamanho: 26,
              fundo: Colors.transparent,
              cor: f ? Cores.escuro.destaque : Colors.white,
              onTap: () => b.alternarFavorito(v));
        },
      ),
    ]);
  }

  Widget _pular(IconData i, String nome, VoidCallback f) => BotaoRedondo(
      icone: i,
      rotulo: nome,
      lado: 56,
      tamanho: 40,
      fundo: Colors.transparent,
      cor: Colors.white,
      onTap: f);
}
