import 'dart:async';

import 'package:flutter/material.dart';

import '../componentes/basicos.dart';
import '../componentes/movimento.dart';
import '../estado/anno.dart';
import '../recomendar/em_alta.dart';
import '../tema/tema.dart';

/// Mostra o que o app entendeu do gosto e deixa corrigir.
Future<void> abrirGosto(BuildContext context) async {
  final anno = Anno.de(context);
  final antes = {...anno.biblioteca.gostos};
  await abrirFolha<void>(context, 'Recomendações', const _Gosto());
  final depois = anno.biblioteca.gostos;
  final mudou = antes.length != depois.length ||
      antes.entries.any((g) => depois[g.key] != g.value);
  if (mudou) await anno.inicio.atualizar();
}

class _Gosto extends StatefulWidget {
  const _Gosto();

  @override
  State<_Gosto> createState() => _GostoState();
}

class _GostoState extends State<_Gosto> {
  /// Guardado ao abrir, para nada mudar de lugar enquanto a pessoa toca.
  List<String>? _nomes;

  Future<void> _recomecar() async {
    final anno = Anno.de(context);
    final sim = await abrirFolha<bool>(
      context,
      'Recomeçar do zero',
      Builder(
        builder: (folha) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6),
                  child: Text('Recomeçar do zero?', style: Letras.folha)),
              Padding(
                  padding: const EdgeInsets.fromLTRB(6, 6, 6, 18),
                  child: Text(
                      'As recomendações esquecem o que você viu e marcou, e os '
                      'vídeos que você escondeu podem voltar. Histórico, '
                      'favoritos e playlists continuam.',
                      style: Letras.detalhe
                          .copyWith(color: Cores.de(folha).textoSuave))),
              BotaoCheio(
                  texto: 'Recomeçar', onTap: () => Navigator.pop(folha, true)),
              const SizedBox(height: 8),
              Etiqueta(
                  texto: 'Cancelar',
                  ativa: false,
                  larga: true,
                  onTap: () => Navigator.pop(folha)),
            ]),
      ),
    );
    if (!(sim ?? false)) return;
    anno.biblioteca.recomecarGosto();
    unawaited(anno.inicio.atualizar());
    if (mounted) setState(() => _nomes = const []);
  }

  @override
  Widget build(BuildContext context) {
    final anno = Anno.de(context);
    final b = anno.biblioteca;
    final c = Cores.de(context);
    final nomes = _nomes ??= anno.recomendador.aprendido();
    Widget titulo(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(6, 20, 6, 10),
        child: Text(t, style: Letras.item));
    return ListenableBuilder(
      listenable: b,
      builder: (context, _) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Text('Recomendações', style: Letras.folha)),
            Padding(
                padding: const EdgeInsets.fromLTRB(6, 6, 6, 0),
                child: Text(
                    'Toque uma vez para ver mais, duas para ver menos e três '
                    'para voltar ao normal.',
                    style: Letras.detalhe.copyWith(color: c.textoSuave))),
            titulo('Gêneros de música'),
            Wrap(spacing: 8, runSpacing: 8, children: [
              for (final g in generos)
                _Marca(
                    nome: nomesDosGeneros[g.id] ?? g.id,
                    chave: 'genero:${g.id}'),
            ]),
            titulo('Artistas e canais'),
            if (nomes.isEmpty)
              Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  child: Text(
                      'Ainda não sei quem você gosta. Assista ou favorite '
                      'alguns vídeos, ou use "Mais assim" nos três pontos.',
                      style: Letras.detalhe.copyWith(color: c.textoSuave)))
            else
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final n in nomes) _Marca(nome: n, chave: n),
              ]),
            const SizedBox(height: 22),
            Etiqueta(
                texto: 'Recomeçar do zero',
                ativa: false,
                larga: true,
                onTap: () => unawaited(_recomecar())),
          ]),
    );
  }
}

class _Marca extends StatelessWidget {
  const _Marca({required this.nome, required this.chave});

  final String nome;
  final String chave;

  @override
  Widget build(BuildContext context) {
    final b = Anno.de(context).biblioteca;
    final c = Cores.de(context);
    final v = b.gostoDe(chave);
    final (fundo, letra) = switch (v) {
      1 => (c.texto, c.fundo),
      -1 => (Colors.transparent, c.textoSuave),
      _ => (c.badge, c.texto),
    };
    return Apertavel(
      onTap: () => b.mudarGosto(chave, switch (v) { 0 => 1, 1 => -1, _ => 0 }),
      rotulo: switch (v) {
        1 => '$nome, ver mais',
        -1 => '$nome, ver menos',
        _ => nome,
      },
      child: ExcludeSemantics(
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 250),
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          decoration: BoxDecoration(
              color: fundo,
              border: Border.all(color: v < 0 ? c.trilho : Colors.transparent),
              borderRadius: BorderRadius.circular(24)),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (v != 0) ...[
              Icon(v > 0 ? Icons.thumb_up_rounded : Icons.thumb_down_rounded,
                  size: 17, color: letra),
              const SizedBox(width: 8),
            ],
            Flexible(
              child: Text(nome,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: Letras.botao.copyWith(color: letra)),
            ),
          ]),
        ),
      ),
    );
  }
}
