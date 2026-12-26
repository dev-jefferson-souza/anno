import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../componentes/basicos.dart';
import '../componentes/movimento.dart';
import '../dados/novidades.dart';
import '../diagnostico.dart';
import '../estado/anno.dart';
import '../estado/guardado.dart';
import '../tema/tema.dart';
import 'gosto.dart';
import 'novidades.dart';

Future<void> abrirAjustes(BuildContext context) =>
    abrirFolha<void>(context, 'Ajustes', const _FolhaDeAjustes());

class _FolhaDeAjustes extends StatefulWidget {
  const _FolhaDeAjustes();

  @override
  State<_FolhaDeAjustes> createState() => _FolhaDeAjustesState();
}

class _FolhaDeAjustesState extends State<_FolhaDeAjustes> {
  bool _copiado = false;

  Future<void> _copiar() async {
    await Clipboard.setData(
        ClipboardData(text: linhasDeDiagnostico.value.join('\n')));
    if (mounted) setState(() => _copiado = true);
  }

  @override
  Widget build(BuildContext context) {
    final c = Cores.de(context);
    final a = Anno.de(context).ajustes;
    Widget nome(String t) => Padding(
        padding: const EdgeInsets.fromLTRB(6, 20, 6, 8),
        child: Text(t, style: Letras.item));
    return ListenableBuilder(
      listenable: a,
      builder: (context, _) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
                padding: EdgeInsets.symmetric(horizontal: 6),
                child: Text('Ajustes', style: Letras.folha)),
            nome('Tamanho dos elementos'),
            Row(children: [
              for (final (i, t) in Tamanho.values.indexed) ...[
                if (i > 0) const SizedBox(width: 6),
                Expanded(
                  child: Apertavel(
                    onTap: () => a.tamanho = t,
                    selecionado: a.tamanho == t,
                    rotulo: t.nome,
                    child: _Tamanho(t, ativo: a.tamanho == t),
                  ),
                ),
              ],
            ]),
            nome('Abrir por padrão em'),
            Escolha(
                opcoes: AbrirEm.values,
                valor: a.abrirEm,
                nome: (x) => x.nome,
                aoEscolher: (x) => a.abrirEm = x),
            Padding(
                padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
                child: Text(a.abrirEm.explicacao,
                    style: Letras.detalhe.copyWith(color: c.textoSuave))),
            nome('Recomendações'),
            Etiqueta(
                texto: 'Ajustar ao meu gosto',
                ativa: false,
                larga: true,
                onTap: () => unawaited(abrirGosto(context))),
            nome('Trechos sem música, no áudio'),
            Escolha<bool>(
                opcoes: const [true, false],
                valor: a.pularSemMusica,
                nome: (p) => p ? 'Pular' : 'Tocar tudo',
                aoEscolher: (p) => a.pularSemMusica = p),
            Padding(
                padding: const EdgeInsets.fromLTRB(6, 8, 6, 0),
                child: Text(
                    'Pula conversa e silêncio dos clipes que já foram '
                    'marcados no SponsorBlock.',
                    style: Letras.detalhe.copyWith(color: c.textoSuave))),
            nome('Tema'),
            Escolha<bool>(
                opcoes: const [false, true],
                valor: a.escuro,
                nome: (e) => e ? 'Escuro' : 'Claro',
                aoEscolher: (e) => a.escuro = e),
            const SizedBox(height: 14),
            Apertavel(
              onTap: () => unawaited(abrirNovidades(context)),
              rotulo: 'O que mudou. $rotuloDaVersao',
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(children: [
                  Expanded(
                    child: Text('O que mudou',
                        style: Letras.detalhe.copyWith(
                            fontWeight: FontWeight.w600, color: c.texto)),
                  ),
                  Text(rotuloDaVersao,
                      style: Letras.detalhe.copyWith(color: c.textoSuave)),
                  const SizedBox(width: 4),
                  Icon(Icons.chevron_right_rounded,
                      size: 18, color: c.textoSuave),
                ]),
              ),
            ),
            Apertavel(
              onTap: _copiar,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                      _copiado
                          ? 'Diagnóstico copiado'
                          : 'Copiar diagnóstico de erros',
                      style: Letras.detalhe.copyWith(
                          fontWeight: FontWeight.w600, color: c.textoSuave)),
                ),
              ),
            ),
          ]),
    );
  }
}

class _Tamanho extends StatelessWidget {
  const _Tamanho(this.t, {required this.ativo});

  final Tamanho t;
  final bool ativo;

  @override
  Widget build(BuildContext context) {
    final c = Cores.de(context);
    final letra = ativo ? c.fundo : c.texto;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 250),
      height: 74,
      width: double.infinity,
      decoration: BoxDecoration(
          color: ativo ? c.texto : c.badge,
          borderRadius: BorderRadius.circular(20)),
      child: ExcludeSemantics(
        child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
          Text('Aa',
              style: TextStyle(
                  fontSize: 20 * t.fator * t.fator,
                  fontWeight: FontWeight.w600,
                  color: letra)),
          const SizedBox(height: 4),
          Text(t.nome,
              maxLines: 1,
              style: Letras.botao.copyWith(fontSize: 13, color: letra)),
        ]),
      ),
    );
  }
}
