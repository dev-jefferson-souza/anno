import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../componentes/dock.dart';
import '../componentes/movimento.dart';
import '../estado/anno.dart';
import '../tema/tema.dart';
import 'busca.dart';
import 'canal.dart';
import 'categorias.dart';
import 'favoritos.dart';
import 'inicio.dart';
import 'playlists.dart';

/// Abas, canal por cima e o dock flutuante.
class Casca extends StatefulWidget {
  const Casca({super.key});

  @override
  State<Casca> createState() => _CascaState();
}

class _CascaState extends State<Casca> {
  final _guarda = PageStorageBucket();
  bool _perguntou = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_perguntou) return;
    _perguntou = true;
    if (!Anno.de(context).ajustes.jaEscolheuGostos) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) abrirCategorias(context, primeiraVez: true);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final anno = Anno.de(context);
    final c = Cores.de(context);
    final escuro = Theme.of(context).brightness == Brightness.dark;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: (escuro ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark)
          .copyWith(
              statusBarColor: Colors.transparent,
              systemNavigationBarColor: c.fundo),
      child: ListenableBuilder(
        listenable: Listenable.merge([anno.aba, anno.canal, anno.playlist]),
        builder: (context, _) {
          final canal = anno.canal.value;
          final playlist = anno.playlist.value;
          final aba = anno.aba.value;
          return PopScope(
            canPop: canal == null && playlist == null && aba == 0,
            onPopInvokedWithResult: (saiu, _) {
              if (saiu) return;
              if (canal != null) {
                anno.canal.value = null;
              } else if (playlist != null) {
                anno.playlist.value = null;
              } else {
                anno.aba.value = 0;
              }
            },
            child: Scaffold(
              resizeToAvoidBottomInset: false,
              body: PageStorage(
                bucket: _guarda,
                child: Stack(children: [
                  Positioned.fill(
                    child: TrocaAnimada(
                      chave: canal ?? playlist ?? aba,
                      child: canal != null
                          ? TelaDoCanal(canal)
                          : playlist != null
                              ? TelaDaPlaylist(playlist)
                              : switch (aba) {
                                  1 => const TelaDeBusca(),
                                  2 => const TelaDeFavoritos(),
                                  _ => const TelaDeInicio(),
                                },
                    ),
                  ),
                  const Positioned(left: 0, right: 0, bottom: 0, child: Dock()),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }
}
