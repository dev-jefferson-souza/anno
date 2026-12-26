import 'package:flutter/material.dart';

import '../componentes/basicos.dart';
import '../estado/anno.dart';
import '../tema/tema.dart';

Future<void> abrirCategorias(BuildContext context,
    {bool primeiraVez = false}) async {
  final ajustes = Anno.de(context).ajustes;
  await abrirFolha<void>(
      context, 'Categorias', _Folha(primeiraVez: primeiraVez));
  if (primeiraVez) ajustes.confirmarGostos();
}

class _Folha extends StatefulWidget {
  const _Folha({required this.primeiraVez});

  final bool primeiraVez;

  @override
  State<_Folha> createState() => _FolhaState();
}

class _FolhaState extends State<_Folha> {
  final _nova = TextEditingController();

  @override
  void dispose() {
    _nova.dispose();
    super.dispose();
  }

  void _criar() {
    Anno.de(context).ajustes.criarCategoria(_nova.text);
    _nova.clear();
  }

  @override
  Widget build(BuildContext context) {
    final c = Cores.de(context);
    final ajustes = Anno.de(context).ajustes;
    return ListenableBuilder(
      listenable: ajustes,
      builder: (context, _) {
        final ligadas = {for (final x in ajustes.ligadas) x.id};
        return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          widget.primeiraVez
                              ? 'Do que você gosta?'
                              : 'Categorias',
                          style: Letras.folha),
                      const SizedBox(height: 4),
                      Text(
                          'Escolha o que aparece no Início. Segure uma para '
                          'trazer para a frente ou apagar.',
                          style:
                              Letras.detalhe.copyWith(color: c.textoSuave)),
                    ]),
              ),
              const SizedBox(height: 16),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final x in ajustes.todas)
                  Etiqueta(
                    texto: x.nome,
                    ativa: ligadas.contains(x.id),
                    onTap: () => ajustes.alternarCategoria(x.id),
                    onLongPress: () => _segurar(x.id, x.nome, x.propria),
                  ),
              ]),
              const SizedBox(height: 16),
              CampoDeTexto(
                controle: _nova,
                dica: 'Criar a sua, como rap nacional',
                acao: TextInputAction.done,
                aoEnviar: (_) => _criar(),
                botao: BotaoRedondo(
                    icone: Icons.add_rounded,
                    rotulo: 'Criar categoria',
                    lado: 44,
                    fundo: Colors.transparent,
                    onTap: _criar),
              ),
              const SizedBox(height: 16),
              BotaoCheio(texto: 'Pronto', onTap: () => Navigator.pop(context)),
            ]);
      },
    );
  }

  Future<void> _segurar(String id, String nome, bool propria) {
    final ajustes = Anno.de(context).ajustes;
    return abrirFolha<void>(
      context,
      nome,
      Builder(
        builder: (context) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                  padding: const EdgeInsets.fromLTRB(6, 0, 6, 14),
                  child: Text(nome, style: Letras.folha)),
              Etiqueta(
                  texto: 'Trazer para a frente',
                  ativa: false,
                  larga: true,
                  onTap: () {
                    ajustes.trazerParaFrente(id);
                    Navigator.pop(context);
                  }),
              if (propria) ...[
                const SizedBox(height: 8),
                Etiqueta(
                    texto: 'Apagar',
                    ativa: false,
                    larga: true,
                    onTap: () {
                      ajustes.apagarCategoria(id);
                      Navigator.pop(context);
                    }),
              ],
            ]),
      ),
    );
  }
}

class CampoDeTexto extends StatelessWidget {
  const CampoDeTexto({
    super.key,
    required this.controle,
    required this.dica,
    required this.aoEnviar,
    this.aoMudar,
    this.acao = TextInputAction.search,
    this.botao,
    this.foco,
  });

  final TextEditingController controle;
  final String dica;
  final ValueChanged<String> aoEnviar;
  final ValueChanged<String>? aoMudar;
  final TextInputAction acao;
  final Widget? botao;
  final FocusNode? foco;

  @override
  Widget build(BuildContext context) {
    final c = Cores.de(context);
    return TextField(
      controller: controle,
      focusNode: foco,
      textInputAction: acao,
      onSubmitted: aoEnviar,
      onChanged: aoMudar,
      style: TextStyle(
          fontSize: 16, fontWeight: FontWeight.w500, color: c.texto),
      decoration: InputDecoration(
        hintText: dica,
        hintStyle: TextStyle(color: c.textoSuave),
        filled: true,
        fillColor: c.badge,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 22, vertical: 17),
        border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(28),
            borderSide: BorderSide.none),
        suffixIcon: botao == null
            ? null
            : Padding(
                padding: const EdgeInsets.only(right: 6), child: botao),
      ),
    );
  }
}
