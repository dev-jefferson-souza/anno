import 'dart:async';

import 'package:flutter/material.dart';

import '../componentes/basicos.dart';
import '../componentes/capa.dart';
import '../componentes/movimento.dart';
import '../componentes/ordenar_lista.dart';
import '../componentes/video.dart';
import '../dados/fonte_de_videos.dart';
import '../dados/playlist.dart';
import '../estado/anno.dart';
import '../tema/tema.dart';
import 'categorias.dart';

String resumoDe(Playlist p) {
  final n = p.itens.length;
  if (n == 0) return 'Vazia';
  final min = p.duracao.inMinutes;
  final tempo = min == 0
      ? ''
      : min < 60
          ? ', $min min'
          : ', ${min ~/ 60} h ${min % 60} min';
  return '$n ${n == 1 ? 'vídeo' : 'vídeos'}$tempo';
}

/// Até quatro capas juntas, como num álbum.
class CapaDaPlaylist extends StatelessWidget {
  const CapaDaPlaylist(this.p, {super.key, required this.lado});

  final Playlist p;
  final double lado;

  @override
  Widget build(BuildContext context) {
    final c = Cores.de(context);
    final v = p.itens;
    final Widget dentro;
    if (v.isEmpty) {
      dentro = ColoredBox(
          color: c.badge,
          child: Icon(Icons.queue_music_rounded,
              size: lado * .4, color: c.textoSuave));
    } else if (v.length < 4) {
      dentro = Capa(v.first, grande: lado > 150);
    } else {
      dentro = GridView.count(
        crossAxisCount: 2,
        padding: EdgeInsets.zero,
        physics: const NeverScrollableScrollPhysics(),
        children: [for (final x in v.take(4)) Capa(x)],
      );
    }
    return Container(
      width: lado,
      height: lado,
      decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(lado * .16),
          boxShadow: sombraDeCapa(c)),
      child: ClipRRect(
          borderRadius: BorderRadius.circular(lado * .16), child: dentro),
    );
  }
}

/// Todas as playlists, dentro de "Sua lista".
class ListaDePlaylists extends StatelessWidget {
  const ListaDePlaylists({super.key});

  @override
  Widget build(BuildContext context) {
    final anno = Anno.de(context);
    final todas = anno.biblioteca.playlists;
    final c = Cores.de(context);
    Widget linha(Widget capa, String nome, String sub, VoidCallback f) =>
        Apertavel(
          onTap: f,
          garantirToque: false,
          child: Padding(
            padding: const EdgeInsets.symmetric(
                horizontal: Medidas.margem, vertical: 8),
            child: Row(children: [
              capa,
              const SizedBox(width: Medidas.vao),
              Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(nome,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: Letras.item.copyWith(fontSize: 16)),
                      const SizedBox(height: 3),
                      Text(sub,
                          style: Letras.detalhe.copyWith(color: c.textoSuave)),
                    ]),
              ),
            ]),
          ),
        );
    return ListView(
      padding: const EdgeInsets.only(bottom: Medidas.reservaDoDock),
      children: [
        Aparece(
          child: linha(
              Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                    color: c.badge, borderRadius: BorderRadius.circular(18)),
                child: const Icon(Icons.add_rounded, size: 32),
              ),
              'Nova playlist',
              'Junte o que quiser ouvir ou ver',
              () => unawaited(_nova(context))),
        ),
        for (final (i, p) in todas.indexed)
          Aparece(
            key: ValueKey(p.id),
            ordem: i + 1,
            child: linha(CapaDaPlaylist(p, lado: 76), p.nome, resumoDe(p),
                () => anno.playlist.value = p.id),
          ),
      ],
    );
  }

  Future<void> _nova(BuildContext context) async {
    final anno = Anno.de(context);
    final nome = await pedirNome(context, 'Nova playlist', 'Criar');
    if (nome != null) {
      anno.playlist.value = anno.biblioteca.criarPlaylist(nome);
    }
  }
}

/// Uma playlist aberta: tocar, embaralhar, ordenar, tirar.
class TelaDaPlaylist extends StatelessWidget {
  const TelaDaPlaylist(this.id, {super.key});

  final String id;

  @override
  Widget build(BuildContext context) {
    final anno = Anno.de(context);
    return ListenableBuilder(
      listenable: anno.biblioteca,
      builder: (context, _) {
        final p = anno.biblioteca.playlist(id);
        if (p == null) return const SizedBox.shrink();
        return Column(children: [
          SizedBox(height: MediaQuery.paddingOf(context).top + 10),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12),
            child: Row(children: [
              BotaoRedondo(
                  icone: Icons.arrow_back_rounded,
                  rotulo: 'Voltar',
                  onTap: () => anno.playlist.value = null),
              const Spacer(),
              BotaoRedondo(
                  icone: Icons.more_horiz_rounded,
                  rotulo: 'Opções da playlist',
                  onTap: () => unawaited(_opcoes(context, anno, p))),
            ]),
          ),
          Expanded(
            child: ListaOrdenavel<ItemVideo>(
              itens: p.itens,
              id: (v) => v.id,
              nome: (v) => v.titulo,
              altura: 94,
              padding: const EdgeInsets.only(bottom: Medidas.reservaDoDock),
              topo: _Topo(p),
              linha: (v) => LinhaDeVideo(v,
                  naPlaylist: p.id, onTap: () => anno.tocar(v, p.itens)),
              aoMover: (de, para) =>
                  anno.biblioteca.moverNaPlaylist(p.id, de, para),
            ),
          ),
        ]);
      },
    );
  }

  Future<void> _opcoes(BuildContext context, Anno anno, Playlist p) =>
      abrirFolha<void>(
        context,
        'Opções da playlist',
        Builder(
          builder: (folha) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                    padding: const EdgeInsets.fromLTRB(6, 0, 6, 16),
                    child: Text(p.nome, style: Letras.folha)),
                Etiqueta(
                    texto: 'Mudar o nome',
                    ativa: false,
                    larga: true,
                    onTap: () async {
                      Navigator.pop(folha);
                      final nome = await pedirNome(
                          context, 'Mudar o nome', 'Salvar',
                          atual: p.nome);
                      if (nome != null) {
                        anno.biblioteca.renomearPlaylist(p.id, nome);
                      }
                    }),
                const SizedBox(height: 8),
                Etiqueta(
                    texto: 'Apagar playlist',
                    ativa: false,
                    larga: true,
                    onTap: () {
                      Navigator.pop(folha);
                      unawaited(_apagar(context, anno, p));
                    }),
              ]),
        ),
      );

  Future<void> _apagar(BuildContext context, Anno anno, Playlist p) =>
      abrirFolha<void>(
        context,
        'Apagar playlist',
        Builder(
          builder: (folha) => Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                    padding: const EdgeInsets.fromLTRB(6, 0, 6, 18),
                    child: Text('Apagar "${p.nome}"?', style: Letras.folha)),
                BotaoCheio(
                    texto: 'Apagar',
                    onTap: () {
                      Navigator.pop(folha);
                      anno.playlist.value = null;
                      anno.biblioteca.apagarPlaylist(p.id);
                    }),
                const SizedBox(height: 8),
                Etiqueta(
                    texto: 'Cancelar',
                    ativa: false,
                    larga: true,
                    onTap: () => Navigator.pop(folha)),
              ]),
        ),
      );
}

class _Topo extends StatelessWidget {
  const _Topo(this.p);

  final Playlist p;

  @override
  Widget build(BuildContext context) {
    final anno = Anno.de(context);
    final c = Cores.de(context);
    return Aparece(
      child: Padding(
        padding:
            const EdgeInsets.fromLTRB(Medidas.margem, 6, Medidas.margem, 16),
        child: Column(children: [
          CapaDaPlaylist(p, lado: 168),
          const SizedBox(height: 20),
          Text(p.nome,
              textAlign: TextAlign.center,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Letras.folha.copyWith(fontSize: 26)),
          const SizedBox(height: 4),
          Text(resumoDe(p),
              style: Letras.detalhe.copyWith(color: c.textoSuave)),
          const SizedBox(height: 18),
          if (p.itens.isEmpty)
            const Aviso('Segure qualquer vídeo, ou toque nos três pontos do '
                'player, e escolha "Adicionar à playlist".')
          else
            Row(children: [
              Expanded(
                  child: BotaoCheio(
                      texto: 'Tocar',
                      onTap: () => anno.tocar(p.itens.first, p.itens))),
              const SizedBox(width: 10),
              BotaoRedondo(
                  icone: Icons.shuffle_rounded,
                  rotulo: 'Embaralhar',
                  lado: 58,
                  tamanho: 26,
                  onTap: () {
                    final fila = [...p.itens]..shuffle();
                    unawaited(anno.tocar(fila.first, fila));
                  }),
            ]),
        ]),
      ),
    );
  }
}

/// Escolhe em quais playlists o vídeo entra. Tocar de novo tira.
Future<void> adicionarAPlaylist(BuildContext context, ItemVideo v) =>
    abrirFolha<void>(context, 'Adicionar à playlist', _Adicionar(v));

class _Adicionar extends StatefulWidget {
  const _Adicionar(this.v);

  final ItemVideo v;

  @override
  State<_Adicionar> createState() => _AdicionarState();
}

class _AdicionarState extends State<_Adicionar> {
  final _nova = TextEditingController();

  @override
  void dispose() {
    _nova.dispose();
    super.dispose();
  }

  void _criar() {
    if (_nova.text.trim().isEmpty) return;
    final b = Anno.de(context).biblioteca;
    b.alternarNaPlaylist(b.criarPlaylist(_nova.text), widget.v);
    _nova.clear();
    FocusScope.of(context).unfocus();
  }

  @override
  Widget build(BuildContext context) {
    final b = Anno.de(context).biblioteca;
    final c = Cores.de(context);
    return ListenableBuilder(
      listenable: b,
      builder: (context, _) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
                padding: EdgeInsets.fromLTRB(6, 0, 6, 14),
                child: Text('Adicionar à playlist', style: Letras.folha)),
            CampoDeTexto(
              controle: _nova,
              dica: 'Nova playlist',
              acao: TextInputAction.done,
              aoEnviar: (_) => _criar(),
              botao: BotaoRedondo(
                  icone: Icons.add_rounded,
                  rotulo: 'Criar playlist',
                  lado: 44,
                  fundo: Colors.transparent,
                  onTap: _criar),
            ),
            const SizedBox(height: 10),
            for (final p in b.playlists)
              Apertavel(
                onTap: () => b.alternarNaPlaylist(p.id, widget.v),
                selecionado: p.tem(widget.v.id),
                garantirToque: false,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 8),
                  child: Row(children: [
                    CapaDaPlaylist(p, lado: 52),
                    const SizedBox(width: 14),
                    Expanded(
                        child: Text(p.nome,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: Letras.item)),
                    AnimatedSwitcher(
                      duration: const Duration(milliseconds: 200),
                      transitionBuilder: (f, a) =>
                          ScaleTransition(scale: a, child: f),
                      child: p.tem(widget.v.id)
                          ? Icon(Icons.check_circle_rounded,
                              key: const ValueKey(true),
                              size: 28,
                              color: c.destaque)
                          : Icon(Icons.add_circle_outline_rounded,
                              key: const ValueKey(false),
                              size: 28,
                              color: c.textoSuave),
                    ),
                  ]),
                ),
              ),
            const SizedBox(height: 10),
            BotaoCheio(texto: 'Pronto', onTap: () => Navigator.pop(context)),
          ]),
    );
  }
}

/// Pergunta um nome. `null` se a pessoa desistir.
Future<String?> pedirNome(BuildContext context, String titulo, String botao,
        {String atual = ''}) =>
    abrirFolha<String>(context, titulo, _Nome(titulo, botao, atual));

class _Nome extends StatefulWidget {
  const _Nome(this.titulo, this.botao, this.atual);

  final String titulo;
  final String botao;
  final String atual;

  @override
  State<_Nome> createState() => _NomeState();
}

class _NomeState extends State<_Nome> {
  late final _texto = TextEditingController(text: widget.atual);
  final _foco = FocusNode();

  @override
  void initState() {
    super.initState();
    _foco.requestFocus();
  }

  @override
  void dispose() {
    _texto.dispose();
    _foco.dispose();
    super.dispose();
  }

  void _pronto() {
    final t = _texto.text.trim();
    if (t.isNotEmpty) Navigator.pop(context, t);
  }

  @override
  Widget build(BuildContext context) => Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 16),
                child: Text(widget.titulo, style: Letras.folha)),
            CampoDeTexto(
                controle: _texto,
                foco: _foco,
                dica: 'Nome',
                acao: TextInputAction.done,
                aoEnviar: (_) => _pronto()),
            const SizedBox(height: 14),
            BotaoCheio(texto: widget.botao, onTap: _pronto),
          ]);
}
