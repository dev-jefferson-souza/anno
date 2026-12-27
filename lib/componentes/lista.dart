import 'dart:async';

import 'package:flutter/material.dart';

import '../dados/fonte_de_videos.dart';
import '../estado/anno.dart';
import '../estado/listas.dart';
import '../tema/tema.dart';
import 'basicos.dart';
import 'movimento.dart';
import 'video.dart';

/// Vídeos em lista, com carregamento ao chegar perto do fim.
class SliverDeVideos extends StatelessWidget {
  const SliverDeVideos(this.lista,
      {super.key, required this.vazio, this.recomenda = false});

  final ListaPaginada<ItemVideo> lista;
  final String vazio;

  /// Lista de recomendação: some com o que a pessoa não quer ver. Na busca e
  /// no canal foi ela quem pediu, então fica.
  final bool recomenda;

  @override
  Widget build(BuildContext context) {
    lista.garantir();
    return ListenableBuilder(
      listenable: lista,
      builder: (context, _) {
        final itens = lista.itens;
        if (itens.isEmpty) {
          return SliverToBoxAdapter(
            child: lista.erro != null
                ? Aviso(erroAmigavel(lista.erro!),
                    acao: 'Tentar de novo', aoAgir: lista.continuar)
                : lista.vazia
                    ? (lista.cansou
                        ? Aviso(vazio,
                            acao: 'Procurar mais', aoAgir: lista.continuar)
                        : Aviso(vazio))
                    : Column(children: [
                        for (var i = 0; i < 6; i++) const LinhaCarregando(),
                        const AvisoDeDemora(),
                      ]),
          );
        }
        return SliverList.builder(
          itemCount: itens.length + 1,
          itemBuilder: (context, i) {
            if (i >= itens.length) return RodapeDaLista(lista);
            if (i >= itens.length - 4 && lista.temMais) {
              WidgetsBinding.instance.addPostFrameCallback((_) => lista.mais());
            }
            final v = itens[i];
            final linha = Aparece(
              key: ValueKey(v.id),
              memoria: lista.memoria,
              chave: v.id,
              ordem: i % 20,
              child: LinhaDeVideo(v, onTap: () {
                final anno = Anno.de(context);
                anno.tocar(
                    v,
                    recomenda
                        ? anno.biblioteca.semEscondidos(lista.itens)
                        : lista.itens);
              }),
            );
            return recomenda
                ? SaiSeEsconder(v, key: ValueKey('sai ${v.id}'), child: linha)
                : linha;
          },
        );
      },
    );
  }
}

/// O que está acontecendo no fim da lista: carregando, falhou, parou ou
/// acabou. Nunca termina calada.
class RodapeDaLista extends StatelessWidget {
  const RodapeDaLista(this.lista, {super.key});

  final ListaPaginada<Object?> lista;

  @override
  Widget build(BuildContext context) {
    final erro = lista.erro;
    if (lista.carregando || lista.temMais) {
      return const Column(children: [LinhaCarregando(), AvisoDeDemora()]);
    }
    if (erro != null) {
      return AvisoLeve(erroAmigavel(erro),
          acao: 'Tentar de novo', aoAgir: lista.continuar);
    }
    if (lista.cansou) {
      return AvisoLeve('Está difícil achar mais com esse filtro.',
          acao: 'Procurar mais', aoAgir: lista.continuar);
    }
    return const AvisoLeve('Você chegou ao fim.');
  }
}

/// Uma linha discreta, com ação opcional.
class AvisoLeve extends StatelessWidget {
  const AvisoLeve(this.texto, {super.key, this.acao, this.aoAgir});

  final String texto;
  final String? acao;
  final VoidCallback? aoAgir;

  @override
  Widget build(BuildContext context) => Aparece(
        key: ValueKey(texto),
        child: Padding(
          padding: const EdgeInsets.symmetric(
              horizontal: Medidas.margem, vertical: 16),
          child: Row(children: [
            Expanded(
              child: Text(texto,
                  style: Letras.detalhe
                      .copyWith(color: Cores.de(context).textoSuave)),
            ),
            if (acao != null) ...[
              const SizedBox(width: 12),
              Etiqueta(texto: acao!, ativa: false, onTap: aoAgir!),
            ],
          ]),
        ),
      );
}

/// Aparece quando o carregamento passa do normal.
class AvisoDeDemora extends StatefulWidget {
  const AvisoDeDemora({super.key});

  @override
  State<AvisoDeDemora> createState() => _AvisoDeDemoraState();
}

class _AvisoDeDemoraState extends State<AvisoDeDemora> {
  late final Timer _espera;
  bool _demorou = false;

  @override
  void initState() {
    super.initState();
    _espera = Timer(const Duration(seconds: 6), () {
      if (mounted) setState(() => _demorou = true);
    });
  }

  @override
  void dispose() {
    _espera.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => _demorou
      ? const AvisoLeve('Ainda procurando. A internet pode estar lenta.')
      : const SizedBox.shrink();
}

class LinhaCarregando extends StatelessWidget {
  const LinhaCarregando({super.key, this.compacta = false});

  final bool compacta;

  @override
  Widget build(BuildContext context) {
    final cor = Cores.de(context).badge.withValues(alpha: .6);
    Widget barra(double fator) => FractionallySizedBox(
          widthFactor: fator,
          child: Container(
              height: 12,
              decoration: BoxDecoration(
                  color: cor, borderRadius: BorderRadius.circular(6))),
        );
    final largura = compacta ? 104.0 : 138.0;
    return ExcludeSemantics(
      child: Padding(
        padding: EdgeInsets.symmetric(
            horizontal: compacta ? 24 : Medidas.margem, vertical: 7),
        child: Row(children: [
          Container(
              width: largura,
              height: largura * 9 / 16 + 2,
              decoration: BoxDecoration(
                  color: cor,
                  borderRadius: BorderRadius.circular(Medidas.cantoMenor))),
          const SizedBox(width: Medidas.vao),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [barra(.9), const SizedBox(height: 8), barra(.5)])),
        ]),
      ),
    );
  }
}
