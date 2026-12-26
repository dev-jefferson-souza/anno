import 'package:flutter/material.dart';

import '../componentes/basicos.dart';
import '../componentes/lista.dart';
import '../componentes/movimento.dart';
import '../dados/fonte_de_videos.dart';
import '../estado/anno.dart';
import '../estado/listas.dart';
import '../tema/tema.dart';
import 'ano.dart';

class TelaDoCanal extends StatefulWidget {
  const TelaDoCanal(this.canal, {super.key});

  final CanalAberto canal;

  @override
  State<TelaDoCanal> createState() => _TelaDoCanalState();
}

class _TelaDoCanalState extends State<TelaDoCanal> {
  ListaPaginada<ItemVideo>? _lista;
  String _chave = '';

  @override
  Widget build(BuildContext context) {
    final anno = Anno.de(context);
    return ListenableBuilder(
      listenable: anno.ajustes,
      builder: (context, _) {
        final p = anno.ajustes.periodo;
        if (_chave != p.rotulo) {
          _chave = p.rotulo;
          _lista = listaDeVideos(
              () => anno.catalogo.canal(widget.canal.id, widget.canal.nome, p));
        }
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(height: MediaQuery.paddingOf(context).top + 10),
          Aparece(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, Medidas.margem, 12),
              child: Row(children: [
                BotaoRedondo(
                    icone: Icons.arrow_back_rounded,
                    rotulo: 'Voltar',
                    onTap: () => anno.canal.value = null),
                const SizedBox(width: 12),
                Expanded(
                    child: Text(widget.canal.nome,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Letras.folha)),
                const SizedBox(width: 12),
                Etiqueta(
                    texto: p.rotulo,
                    ativa: false,
                    onTap: () => abrirAno(context)),
              ]),
            ),
          ),
          Expanded(
            child: TrocaAnimada(
              chave: p.rotulo,
              child: CustomScrollView(slivers: [
                SliverDeVideos(_lista!,
                    vazio: 'Não achei vídeos desse canal nesse período.'),
                const SliverToBoxAdapter(
                    child: SizedBox(height: Medidas.reservaDoDock)),
              ]),
            ),
          ),
        ]);
      },
    );
  }
}
