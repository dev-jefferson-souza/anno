import 'package:flutter/material.dart';

import '../componentes/basicos.dart';
import '../dados/novidades.dart';
import '../tema/tema.dart';

Future<void> abrirNovidades(BuildContext context) =>
    abrirFolha<void>(context, 'O que mudou', const _FolhaDeNovidades());

class _FolhaDeNovidades extends StatelessWidget {
  const _FolhaDeNovidades();

  @override
  Widget build(BuildContext context) {
    final c = Cores.de(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Padding(
          padding: EdgeInsets.symmetric(horizontal: 6),
          child: Text('O que mudou', style: Letras.folha),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(6, 4, 6, 16),
          child: Text(
            rotuloDaVersao,
            style: Letras.detalhe.copyWith(color: c.textoSuave),
          ),
        ),
        for (final (i, nota) in historicoDeVersoes.indexed) ...[
          if (i > 0) const SizedBox(height: 12),
          _BlocoDeVersao(nota, atual: i == 0),
        ],
      ],
    );
  }
}

class _BlocoDeVersao extends StatelessWidget {
  const _BlocoDeVersao(this.nota, {required this.atual});

  final NotaDeVersao nota;
  final bool atual;

  @override
  Widget build(BuildContext context) {
    final c = Cores.de(context);
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: c.badge,
        borderRadius: BorderRadius.circular(Medidas.cantoMenor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Text(
              'v${nota.versao}',
              style: Letras.item.copyWith(
                color: atual ? c.destaque : c.texto,
              ),
            ),
            if (atual) ...[
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                decoration: BoxDecoration(
                  color: c.destaque.withValues(alpha: .16),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  'Atual',
                  style: Letras.detalhe.copyWith(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: c.destaque,
                  ),
                ),
              ),
            ],
            const Spacer(),
            Text(
              nota.data,
              style: Letras.detalhe.copyWith(color: c.textoSuave),
            ),
          ]),
          const SizedBox(height: 10),
          for (final (j, item) in nota.mudancas.indexed) ...[
            if (j > 0) const SizedBox(height: 6),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '• ',
                  style: Letras.detalhe.copyWith(color: c.textoSuave),
                ),
                Expanded(
                  child: Text(item, style: Letras.detalhe),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
