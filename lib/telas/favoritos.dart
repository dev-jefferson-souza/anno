import 'package:flutter/material.dart';

import '../componentes/basicos.dart';
import '../componentes/movimento.dart';
import '../componentes/video.dart';
import '../estado/anno.dart';
import '../tema/tema.dart';
import 'playlists.dart';

enum _Aba {
  favoritos('Favoritos'),
  playlists('Playlists'),
  historico('Histórico');

  const _Aba(this.nome);
  final String nome;
}

class TelaDeFavoritos extends StatefulWidget {
  const TelaDeFavoritos({super.key});

  @override
  State<TelaDeFavoritos> createState() => _TelaDeFavoritosState();
}

class _TelaDeFavoritosState extends State<TelaDeFavoritos> {
  _Aba _aba = _Aba.favoritos;
  final _memoria = <Object>{};

  @override
  Widget build(BuildContext context) {
    final anno = Anno.de(context);
    final b = anno.biblioteca;
    return ListenableBuilder(
      listenable: b,
      builder: (context, _) {
        final historico = _aba == _Aba.historico;
        final itens = historico ? b.historico : b.favoritos;
        return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(height: MediaQuery.paddingOf(context).top + 14),
          const Aparece(
              child: Padding(
                  padding: EdgeInsets.symmetric(
                      horizontal: Medidas.margem, vertical: 8),
                  child: Text('Sua lista', style: Letras.titulo))),
          Aparece(
            ordem: 1,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(Medidas.margem, 10, 12, 8),
              child: Row(children: [
                for (final a in _Aba.values) ...[
                  if (a.index > 0) const SizedBox(width: 8),
                  Etiqueta(
                      texto: a.nome,
                      ativa: a == _aba,
                      onTap: () => setState(() => _aba = a)),
                ],
                const Spacer(),
                if (historico && b.historico.isNotEmpty)
                  BotaoRedondo(
                      icone: Icons.delete_outline_rounded,
                      rotulo: 'Limpar histórico',
                      lado: 44,
                      fundo: Colors.transparent,
                      onTap: () => _confirmar(context)),
              ]),
            ),
          ),
          Expanded(
            child: TrocaAnimada(
              chave: '$_aba ${itens.isEmpty}',
              child: _aba == _Aba.playlists
                  ? const ListaDePlaylists()
                  : itens.isEmpty
                      ? Align(
                          alignment: Alignment.topLeft,
                          child: Aviso(historico
                              ? 'O que você assistir aparece aqui.'
                              : 'Toque no coração do player para guardar um '
                                  'vídeo aqui.'))
                      : ListView.builder(
                          padding: const EdgeInsets.only(
                              bottom: Medidas.reservaDoDock),
                          itemCount: itens.length,
                          itemBuilder: (context, i) => Aparece(
                            key: ValueKey(itens[i].id),
                            memoria: _memoria,
                            chave: '$_aba ${itens[i].id}',
                            ordem: i,
                            child: LinhaDeVideo(itens[i],
                                onTap: () => anno.tocar(itens[i], itens)),
                          ),
                        ),
            ),
          ),
        ]);
      },
    );
  }

  Future<void> _confirmar(BuildContext context) => abrirFolha<void>(
        context,
        'Limpar histórico',
        Builder(
          builder: (context) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Padding(
                    padding: EdgeInsets.fromLTRB(6, 0, 6, 18),
                    child:
                        Text('Limpar todo o histórico?', style: Letras.folha)),
                BotaoCheio(
                    texto: 'Limpar',
                    onTap: () {
                      Anno.de(context).biblioteca.limparHistorico();
                      Navigator.pop(context);
                    }),
                const SizedBox(height: 8),
                Etiqueta(
                    texto: 'Cancelar',
                    ativa: false,
                    larga: true,
                    onTap: () => Navigator.pop(context)),
              ]),
        ),
      );
}
