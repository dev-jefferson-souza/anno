import 'package:flutter/material.dart';

import '../componentes/basicos.dart';
import '../componentes/movimento.dart';
import '../dados/filtro_ano.dart';
import '../estado/anno.dart';
import '../tema/tema.dart';

Future<void> abrirAno(BuildContext context) =>
    abrirFolha<void>(context, 'Escolher ano', const _FolhaDoAno());

class _FolhaDoAno extends StatefulWidget {
  const _FolhaDoAno();

  @override
  State<_FolhaDoAno> createState() => _FolhaDoAnoState();
}

class _FolhaDoAnoState extends State<_FolhaDoAno> {
  Periodo? _escolhido;

  @override
  Widget build(BuildContext context) {
    final c = Cores.de(context);
    final ajustes = Anno.de(context).ajustes;
    final p = _escolhido ??= ajustes.periodo;
    final hoje = DateTime.now().year;
    return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child:
                  Text(p.titulo, style: Letras.titulo.copyWith(fontSize: 34))),
          const SizedBox(height: 18),
          Escolha<bool>(
            opcoes: const [false, true],
            valor: p.somente,
            nome: (s) => s ? 'Só esse ano' : 'Até esse ano',
            aoEscolher: (s) =>
                setState(() => _escolhido = p.com(somente: s)),
          ),
          const SizedBox(height: 14),
          GridView.count(
            crossAxisCount: 4,
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 2,
            crossAxisSpacing: 2,
            childAspectRatio: 1.8,
            children: [
              for (var a = hoje; a >= 2005; a--)
                Apertavel(
                  selecionado: a == p.ano,
                  garantirToque: false,
                  onTap: () => setState(
                      () => _escolhido = p.com(ano: a)),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 220),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                        color: a == p.ano ? c.texto : Colors.transparent,
                        borderRadius: BorderRadius.circular(24)),
                    child: Text('$a',
                        style: Letras.botao.copyWith(
                            fontSize: 16,
                            color: a == p.ano ? c.fundo : c.texto)),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 14),
          Escolha<bool>(
            opcoes: const [false, true],
            valor: p.brasil,
            nome: (b) => b ? 'Só do Brasil' : 'Todos os países',
            aoEscolher: (b) => setState(() => _escolhido = p.com(brasil: b)),
          ),
          const SizedBox(height: 14),
          BotaoCheio(
              texto: 'Mostrar vídeos',
              onTap: () {
                Navigator.pop(context);
                ajustes.periodo = p;
              }),
        ]);
  }
}
