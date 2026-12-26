import 'dart:async';

import 'package:flutter/material.dart';

import '../componentes/basicos.dart';
import '../componentes/lista.dart';
import '../componentes/movimento.dart';
import '../dados/catalogo.dart';
import '../dados/fonte_de_videos.dart';
import '../estado/anno.dart';
import '../estado/listas.dart';
import '../tema/tema.dart';
import 'ano.dart';
import 'categorias.dart';

class TelaDeBusca extends StatefulWidget {
  const TelaDeBusca({super.key});

  @override
  State<TelaDeBusca> createState() => _TelaDeBuscaState();
}

class _TelaDeBuscaState extends State<TelaDeBusca> {
  final _texto = TextEditingController();
  final _foco = FocusNode();
  Timer? _espera;
  List<String> _sugestoes = const [];
  String? _termo;
  Ordem _ordem = Ordem.relevancia;
  ListaPaginada<ItemVideo>? _lista;
  String _chave = '';

  @override
  void dispose() {
    _espera?.cancel();
    _texto.dispose();
    _foco.dispose();
    super.dispose();
  }

  void _digitou(String t) {
    _espera?.cancel();
    setState(() {
      _termo = null;
      if (t.trim().isEmpty) _sugestoes = const [];
    });
    if (t.trim().isEmpty) return;
    final catalogo = Anno.de(context).catalogo;
    _espera = Timer(const Duration(milliseconds: 280), () async {
      try {
        final s = await catalogo.sugestoes(t.trim());
        if (mounted && _texto.text == t) setState(() => _sugestoes = s);
      } catch (_) {
        // Sem sugestão a busca continua funcionando.
      }
    });
  }

  void _buscar(String t) {
    final termo = t.trim();
    if (termo.isEmpty) return;
    _espera?.cancel();
    _foco.unfocus();
    _texto.text = termo;
    Anno.de(context).biblioteca.lembrarBusca(termo);
    setState(() => _termo = termo);
  }

  /// Uma lista por combinação de termo, ordem e período.
  ListaPaginada<ItemVideo> _listaAtual(Anno anno) {
    final p = anno.ajustes.periodo;
    final chave = '$_termo|${_ordem.name}|${p.rotulo}';
    if (chave != _chave) {
      _chave = chave;
      final termo = _termo!;
      final ordem = _ordem;
      _lista =
          listaDeVideos(() => anno.catalogo.buscar(termo, p, ordem: ordem));
    }
    return _lista!;
  }

  @override
  Widget build(BuildContext context) {
    final anno = Anno.de(context);
    return ListenableBuilder(
      listenable: Listenable.merge([anno.ajustes, anno.biblioteca]),
      builder: (context, _) => Column(children: [
        SizedBox(height: MediaQuery.paddingOf(context).top + 16),
        Aparece(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: Medidas.margem),
            child: CampoDeTexto(
              controle: _texto,
              foco: _foco,
              dica: 'Música, jogo, canal',
              aoEnviar: _buscar,
              aoMudar: _digitou,
              botao: _texto.text.isEmpty
                  ? null
                  : BotaoRedondo(
                      icone: Icons.close_rounded,
                      rotulo: 'Limpar',
                      lado: 44,
                      fundo: Colors.transparent,
                      onTap: () {
                        _texto.clear();
                        _digitou('');
                        _foco.requestFocus();
                      }),
            ),
          ),
        ),
        Aparece(
          ordem: 1,
          child: SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.fromLTRB(
                Medidas.margem, 12, Medidas.margem, 8),
            child: Row(children: [
              Etiqueta(
                  texto: anno.ajustes.periodo.rotulo,
                  ativa: false,
                  onTap: () => abrirAno(context)),
              for (final o in Ordem.values) ...[
                const SizedBox(width: 8),
                Etiqueta(
                    texto: o.nome,
                    ativa: o == _ordem,
                    onTap: () => setState(() => _ordem = o)),
              ],
            ]),
          ),
        ),
        Expanded(
          child: TrocaAnimada(
            chave: _termo == null
                ? 'antes'
                : '$_termo${_ordem.name}${anno.ajustes.periodo.rotulo}',
            child: _termo == null
                ? _antes(anno)
                : CustomScrollView(
                    keyboardDismissBehavior:
                        ScrollViewKeyboardDismissBehavior.onDrag,
                    slivers: [
                      SliverDeVideos(_listaAtual(anno),
                          vazio: 'Nada encontrado nesse período. Tente outro '
                              'nome ou mude o ano.'),
                      const SliverToBoxAdapter(
                          child: SizedBox(height: Medidas.reservaDoDock)),
                    ],
                  ),
          ),
        ),
      ]),
    );
  }

  Widget _antes(Anno anno) {
    final digitando = _texto.text.trim().isNotEmpty;
    final linhas = digitando ? _sugestoes : anno.biblioteca.buscas;
    if (linhas.isEmpty) {
      return Align(
          alignment: Alignment.topLeft,
          child: digitando
              ? const SizedBox.shrink()
              : Aviso('Busque qualquer coisa. Os resultados param em '
                  '${anno.ajustes.periodo.ano}.'));
    }
    return ListView.builder(
      padding: const EdgeInsets.only(bottom: Medidas.reservaDoDock),
      keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
      itemCount: linhas.length,
      itemBuilder: (context, i) => Aparece(
        key: ValueKey(linhas[i]),
        ordem: i,
        child: Row(children: [
          Expanded(
            child: Apertavel(
              onTap: () => _buscar(linhas[i]),
              garantirToque: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(Medidas.margem, 14, 8, 14),
                child: Row(children: [
                  Icon(
                      digitando
                          ? Icons.search_rounded
                          : Icons.history_rounded,
                      size: 22,
                      color: Cores.de(context).textoSuave),
                  const SizedBox(width: 14),
                  Expanded(
                      child: Text(linhas[i],
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 16))),
                ]),
              ),
            ),
          ),
          if (!digitando)
            BotaoRedondo(
                icone: Icons.close_rounded,
                rotulo: 'Esquecer ${linhas[i]}',
                tamanho: 19,
                fundo: Colors.transparent,
                cor: Cores.de(context).textoSuave,
                onTap: () => anno.biblioteca.esquecerBusca(linhas[i])),
          const SizedBox(width: 8),
        ]),
      ),
    );
  }
}
