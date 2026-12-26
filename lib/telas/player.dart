import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../componentes/basicos.dart';
import '../componentes/capa.dart';
import '../componentes/lista.dart';
import '../componentes/movimento.dart';
import '../componentes/video.dart';
import '../dados/catalogo.dart';
import '../dados/fonte_de_videos.dart';
import '../dados/textos.dart';
import '../estado/anno.dart';
import '../estado/listas.dart';
import '../player/reprodutor.dart';
import '../tema/tema.dart';
import 'player_audio.dart';

Future<void> abrirPlayer(BuildContext context) {
  final parado = MediaQuery.disableAnimationsOf(context);
  return Navigator.of(context).push(PageRouteBuilder<void>(
    settings: const RouteSettings(name: 'player'),
    transitionDuration:
        parado ? Duration.zero : const Duration(milliseconds: 460),
    reverseTransitionDuration:
        parado ? Duration.zero : const Duration(milliseconds: 260),
    pageBuilder: (_, __, ___) => const TelaDoPlayer(),
    transitionsBuilder: (_, animacao, __, filho) => SlideTransition(
      position: Tween(begin: const Offset(0, 1), end: Offset.zero).animate(
          CurvedAnimation(
              parent: animacao,
              curve: Movimento.curva,
              reverseCurve: Curves.easeInCubic)),
      child: filho,
    ),
  ));
}

class TelaDoPlayer extends StatefulWidget {
  const TelaDoPlayer({super.key});

  @override
  State<TelaDoPlayer> createState() => _TelaDoPlayerState();
}

class _TelaDoPlayerState extends State<TelaDoPlayer> {
  bool _comentarios = false;

  /// No áudio, a capa encolhe quando a lista rola.
  bool _rolou = false;
  String? _id;
  ListaPaginada<ItemVideo>? _relacionados;
  ListaPaginada<Comentario>? _lidos;

  void _preparar(Anno anno, ItemVideo v) {
    if (_id == v.id) return;
    _id = v.id;
    _rolou = false;
    final p = anno.ajustes.periodo;
    _relacionados = listaDeVideos(() async {
      final r = await anno.recomendador.parecidos(v, p);
      // Mantém a música tocando quando a fila acaba.
      if (anno.reprodutor.atual.value?.id == v.id &&
          proximos(anno.reprodutor).length < 3) {
        anno.reprodutor.completarFila(r.take(8).toList());
      }
      return Pagina(r);
    });
    _lidos = ListaPaginada(() => anno.catalogo.comentarios(v, p),
        (c) => '${c.autor}${c.texto}');
  }

  @override
  Widget build(BuildContext context) {
    final anno = Anno.de(context);
    final r = anno.reprodutor;
    final c = Cores.de(context);
    return Scaffold(
      body: ListenableBuilder(
        listenable: Listenable.merge([r.atual, r.modo]),
        builder: (context, _) {
          final v = r.atual.value;
          if (v == null) return const SizedBox.shrink();
          _preparar(anno, v);
          return Stack(children: [
            LuzAmbiente(v, r),
            SafeArea(
              child: Column(children: [
                _topo(r),
                const SizedBox(height: 14),
                GestureDetector(
                  onVerticalDragEnd: (d) {
                    if ((d.primaryVelocity ?? 0) > 300) Navigator.pop(context);
                  },
                  child: AnimatedSize(
                    duration: MediaQuery.disableAnimationsOf(context)
                        ? Duration.zero
                        : const Duration(milliseconds: 420),
                    curve: Movimento.curva,
                    alignment: Alignment.topCenter,
                    child: TrocaAnimada(
                      chave: '${r.modo.value} $_rolou',
                      child: r.modo.value == Modo.video
                          ? _Arte(v, r)
                          : CarrosselDeCapas(r,
                              lado: _rolou
                                  ? 96
                                  : min(252,
                                      MediaQuery.sizeOf(context).height * .27)),
                    ),
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 12, 24, 2),
                  child: Row(children: [
                    Etiqueta(
                        texto: 'A seguir',
                        ativa: !_comentarios,
                        discreta: true,
                        onTap: () => setState(() => _comentarios = false)),
                    const SizedBox(width: 6),
                    Etiqueta(
                        texto: 'Comentários',
                        ativa: _comentarios,
                        discreta: true,
                        onTap: () => setState(() => _comentarios = true)),
                  ]),
                ),
                Expanded(child: _lista(v, r)),
                _Controles(v, r, c),
              ]),
            ),
          ]);
        },
      ),
    );
  }

  Widget _topo(Reprodutor r) => Padding(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
        child: Row(children: [
          BotaoRedondo(
              icone: Icons.keyboard_arrow_down_rounded,
              tamanho: 28,
              rotulo: 'Fechar player',
              fundo: Cores.de(context).elevada,
              onTap: () => Navigator.pop(context)),
          Expanded(
            child: r.modo.value == Modo.audio
                ? Text('Só áudio, menos dados',
                    textAlign: TextAlign.center,
                    style:
                        Letras.detalhe.copyWith(fontWeight: FontWeight.w600))
                : _Qualidade(r),
          ),
          BotaoRedondo(
              icone: Icons.more_horiz_rounded,
              rotulo: 'Opções',
              fundo: Cores.de(context).elevada,
              onTap: () => abrirOpcoes(context, r.atual.value!)),
        ]),
      );

  Widget _lista(ItemVideo v, Reprodutor r) => ShaderMask(
        blendMode: BlendMode.dstIn,
        shaderCallback: (area) => const LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            stops: [0, .03, .88, 1],
            colors: [
              Color(0x00000000),
              Color(0xFF000000),
              Color(0xFF000000),
              Color(0x00000000)
            ]).createShader(area),
        child: NotificationListener<ScrollUpdateNotification>(
          onNotification: (n) {
            final y = n.metrics.pixels;
            if (y > 24 && !_rolou) setState(() => _rolou = true);
            if (y <= 0 && _rolou) setState(() => _rolou = false);
            return false;
          },
          child: TrocaAnimada(
            chave: '${v.id} $_comentarios',
            child:
                _comentarios ? _Comentarios(v, _lidos!) : _ASeguir(_relacionados!),
          ),
        ),
      );
}

class _Arte extends StatelessWidget {
  const _Arte(this.v, this.r);

  final ItemVideo v;
  final Reprodutor r;

  @override
  Widget build(BuildContext context) {
    final tela = MediaQuery.sizeOf(context);
    final cheia = min(tela.width - 48, tela.height * .27 * 16 / 9);
    return Center(
      child: Container(
        width: cheia,
        height: cheia * 9 / 16,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(26),
          boxShadow: const [
            BoxShadow(
                color: Color(0x80000000),
                blurRadius: 36,
                spreadRadius: -8,
                offset: Offset(0, 18))
          ],
        ),
        child: Stack(fit: StackFit.expand, children: [
          Capa(v, grande: true, key: ValueKey(v.id)),
          ValueListenableBuilder(
            valueListenable: r.qualidadeAtual,
            // Até a imagem chegar, a capa segura o lugar.
            builder: (context, q, _) =>
                q == null ? const SizedBox.shrink() : r.imagem(),
          ),
          Positioned(
              right: 6,
              bottom: 6,
              child: BotaoRedondo(
                  icone: Icons.fullscreen_rounded,
                  rotulo: 'Tela cheia',
                  lado: 40,
                  fundo: const Color(0x73000000),
                  cor: Colors.white,
                  onTap: () => _telaCheia(context)),
            ),
        ]),
      ),
    );
  }

  Future<void> _telaCheia(BuildContext context) async {
    await SystemChrome.setPreferredOrientations(
        [DeviceOrientation.landscapeLeft, DeviceOrientation.landscapeRight]);
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    if (context.mounted) {
      await Navigator.of(context).push(PageRouteBuilder<void>(
        pageBuilder: (_, __, ___) => ColoredBox(
            color: Colors.black, child: r.imagem(comControles: true)),
        transitionsBuilder: (_, a, __, f) => FadeTransition(opacity: a, child: f),
      ));
    }
    await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
    await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  }
}

class _ASeguir extends StatelessWidget {
  const _ASeguir(this.relacionados);

  final ListaPaginada<ItemVideo> relacionados;

  @override
  Widget build(BuildContext context) {
    final r = Anno.de(context).reprodutor;
    relacionados.garantir();
    return ListenableBuilder(
      listenable: Listenable.merge([r.fila, relacionados]),
      builder: (context, _) {
        final seguir = proximos(r).take(20).toList();
        final naFila = {for (final v in r.fila.value) v.id};
        final outros = [
          for (final v in relacionados.itens)
            if (!naFila.contains(v.id)) v
        ];
        return ListView(
            padding: const EdgeInsets.only(top: 4, bottom: 30),
            children: [
              for (final (i, v) in seguir.indexed)
                Aparece(
                  key: ValueKey('fila ${v.id}'),
                  memoria: relacionados.memoria,
                  chave: 'fila ${v.id}',
                  ordem: i,
                  child: LinhaDeVideo(v,
                      compacta: true,
                      // Dentro da fila o modo escolhido na tela continua.
                      onTap: () => r.tocar(v, r.fila.value)),
                ),
              if (relacionados.carregando)
                for (var i = 0; i < 3; i++)
                  const LinhaCarregando(compacta: true),
              if (outros.isNotEmpty) ...[
                const Padding(
                    padding: EdgeInsets.fromLTRB(24, 18, 24, 6),
                    child: Text('Recomendados', style: Letras.secao)),
                for (final (i, v) in outros.indexed)
                  Aparece(
                    key: ValueKey('rec ${v.id}'),
                    memoria: relacionados.memoria,
                    chave: 'rec ${v.id}',
                    ordem: i,
                    child: LinhaDeVideo(v,
                        compacta: true,
                        onTap: () =>
                            Anno.de(context).tocar(v, [v, ...outros.where((x) => x.id != v.id)])),
                  ),
              ],
              if (seguir.isEmpty && outros.isEmpty && !relacionados.carregando)
                const Aviso('Nada na fila.'),
            ]);
      },
    );
  }
}

class _Comentarios extends StatelessWidget {
  const _Comentarios(this.v, this.lista);

  final ItemVideo v;
  final ListaPaginada<Comentario> lista;

  @override
  Widget build(BuildContext context) {
    final c = Cores.de(context);
    lista.garantir();
    return ListenableBuilder(
      listenable: lista,
      builder: (context, _) => ListView(
          padding: const EdgeInsets.only(top: 4, bottom: 30),
          children: [
            if (lista.itens.any((x) => x.incerto))
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 2, 24, 6),
                child: Text(
                    'O YouTube só informa o ano aproximado. Alguns podem ser '
                    'do ano seguinte.',
                    style: Letras.detalhe.copyWith(color: c.textoSuave)),
              ),
            for (final (i, x) in lista.itens.indexed)
              Aparece(
                key: ValueKey('${x.autor}${x.texto}'),
                memoria: lista.memoria,
                chave: '${x.autor}${x.texto}',
                ordem: i % 20,
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 24, vertical: 9),
                  child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        _Inicial(x.autor),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                    x.quando.isEmpty
                                        ? x.autor
                                        : '${x.autor}, ${x.quando}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: Letras.detalhe
                                        .copyWith(color: c.textoSuave)),
                                const SizedBox(height: 2),
                                Text(x.texto,
                                    style: const TextStyle(
                                        fontSize: 15, height: 1.35)),
                              ]),
                        ),
                      ]),
                ),
              ),
            if (lista.carregando)
              const Padding(
                padding: EdgeInsets.all(24),
                child: Center(child: CircularProgressIndicator()),
              ),
            if (lista.erro != null)
              Aviso(erroAmigavel(lista.erro!),
                  acao: 'Tentar de novo', aoAgir: lista.recarregar),
            if (lista.vazia && !lista.temMais)
              const Aviso('Não achei comentários desse período.'),
            if (!lista.carregando && lista.comecou)
              Padding(
                padding: const EdgeInsets.fromLTRB(24, 10, 24, 0),
                child: Wrap(spacing: 8, runSpacing: 8, children: [
                  if (lista.temMais)
                    Etiqueta(
                        texto: 'Carregar mais',
                        ativa: false,
                        onTap: lista.mais),
                  Etiqueta(
                      texto: 'Comentar no YouTube',
                      ativa: false,
                      onTap: () => abrirNoYoutube(v.id)),
                ]),
              ),
          ]),
    );
  }
}

class _Inicial extends StatelessWidget {
  const _Inicial(this.nome);

  final String nome;

  static const _cores = [
    Color(0xFF7A3B4E),
    Color(0xFF2F5B70),
    Color(0xFF4D5A2E),
    Color(0xFF6B4A23),
    Color(0xFF514080),
    Color(0xFF2C6156),
  ];

  @override
  Widget build(BuildContext context) {
    final limpo = nome.replaceFirst('@', '').trim();
    return ExcludeSemantics(
      child: Container(
        width: 34,
        height: 34,
        alignment: Alignment.center,
        decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: _cores[nome.hashCode.abs() % _cores.length]),
        child: Text(
            limpo.isEmpty ? '?' : limpo.characters.first.toUpperCase(),
            style: const TextStyle(
                color: Colors.white,
                fontSize: 14,
                fontWeight: FontWeight.w600)),
      ),
    );
  }
}

class _Controles extends StatelessWidget {
  const _Controles(this.v, this.r, this.c);

  final ItemVideo v;
  final Reprodutor r;
  final Cores c;

  @override
  Widget build(BuildContext context) {
    final b = Anno.de(context).biblioteca;
    final baixo = MediaQuery.sizeOf(context).height < 720;
    return Padding(
      padding: EdgeInsets.fromLTRB(24, 10, 24, baixo ? 2 : 10),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(children: [
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(v.titulo,
                      maxLines: baixo ? 1 : 2,
                      overflow: TextOverflow.ellipsis,
                      style: Letras.folha.copyWith(height: 1.18)),
                  const SizedBox(height: 4),
                  Text(detalhesDe(v),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 15, color: c.textoSuave)),
                ]),
          ),
          ListenableBuilder(
            listenable: b,
            builder: (context, _) {
              final f = b.ehFavorito(v.id);
              return BotaoRedondo(
                  icone: f
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  rotulo: f ? 'Tirar dos favoritos' : 'Favoritar',
                  tamanho: 28,
                  fundo: Colors.transparent,
                  cor: f ? c.destaque : c.texto,
                  onTap: () => b.alternarFavorito(v));
            },
          ),
        ]),
        ValueListenableBuilder(
          valueListenable: r.erro,
          builder: (context, e, _) => e == null
              ? const SizedBox.shrink()
              : Padding(
                  padding: const EdgeInsets.only(top: 10),
                  child: Row(children: [
                    Expanded(
                        child: Text('Não consegui tocar este.',
                            style: Letras.detalhe
                                .copyWith(color: c.destaque))),
                    Etiqueta(
                        texto: 'Abrir no YouTube',
                        ativa: false,
                        onTap: () => abrirNoYoutube(v.id)),
                  ])),
        ),
        SizedBox(height: baixo ? 8 : 16),
        Row(children: [
          Expanded(
              flex: 92,
              child: _Lateral(
                  Icons.skip_previous_rounded, 'Anterior', r.skipToPrevious)),
          const SizedBox(width: 14),
          Expanded(
              flex: 126,
              child: Container(
            height: baixo ? 64 : 76,
            decoration: BoxDecoration(
              color: c.acao,
              borderRadius: BorderRadius.circular(38),
              border: Border.all(color: const Color(0x33FFFFFF)),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x73000000),
                    blurRadius: 26,
                    spreadRadius: -6,
                    offset: Offset(0, 14))
              ],
            ),
            child: const BotaoTocarLargo(),
          )),
          const SizedBox(width: 14),
          Expanded(
              flex: 92,
              child: _Lateral(
                  Icons.skip_next_rounded, 'Próximo', r.skipToNext)),
        ]),
        SizedBox(height: baixo ? 4 : 14),
        _Progresso(r, c),
        SizedBox(height: baixo ? 0 : 4),
        FaixaDeAcoes(r, meio: _Modo(r, c)),
      ]),
    );
  }
}

/// O mesmo tocar e pausar, ocupando o botão vermelho inteiro.
class BotaoTocarLargo extends StatelessWidget {
  const BotaoTocarLargo({super.key});

  @override
  Widget build(BuildContext context) {
    final r = Anno.de(context).reprodutor;
    return ListenableBuilder(
      listenable: Listenable.merge([r.tocando, r.carregando]),
      builder: (context, _) {
        final toca = r.tocando.value;
        final espera = r.carregando.value;
        return Apertavel(
          onTap: espera ? null : (toca ? r.pause : r.play),
          rotulo: espera ? 'Carregando' : (toca ? 'Pausar' : 'Tocar'),
          garantirToque: false,
          child: SizedBox.expand(
            child: Center(
              child: espera
                  ? const SizedBox.square(
                      dimension: 28,
                      child: CircularProgressIndicator(
                          strokeWidth: 3, color: Colors.white))
                  : AnimatedSwitcher(
                      duration: const Duration(milliseconds: 180),
                      transitionBuilder: (f, a) => ScaleTransition(
                          scale: a,
                          child: FadeTransition(opacity: a, child: f)),
                      child: Icon(
                          toca
                              ? Icons.pause_rounded
                              : Icons.play_arrow_rounded,
                          key: ValueKey(toca),
                          size: 44,
                          color: Colors.white),
                    ),
            ),
          ),
        );
      },
    );
  }
}

class _Lateral extends StatelessWidget {
  const _Lateral(this.icone, this.rotulo, this.onTap);

  final IconData icone;
  final String rotulo;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = Cores.de(context);
    return Apertavel(
      onTap: onTap,
      rotulo: rotulo,
      garantirToque: false,
      child: Container(
        height: 60,
        decoration: BoxDecoration(
            color: c.elevada,
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: c.brilhoDaBorda),
            boxShadow: sombraAlta(c)),
        child: Icon(icone, size: 32),
      ),
    );
  }
}

class _Progresso extends StatefulWidget {
  const _Progresso(this.r, this.c);

  final Reprodutor r;
  final Cores c;

  @override
  State<_Progresso> createState() => _ProgressoState();
}

class _ProgressoState extends State<_Progresso> {
  /// Enquanto arrasta, o dedo manda e o player espera.
  double? _arrasto;

  @override
  Widget build(BuildContext context) {
    final r = widget.r;
    final letra = Letras.detalhe.copyWith(
        color: widget.c.textoSuave,
        fontFeatures: const [FontFeature.tabularFigures()]);
    return ListenableBuilder(
      listenable: Listenable.merge([r.posicao, r.duracao]),
      builder: (context, _) {
        final total = r.duracao.value.inMilliseconds.toDouble();
        final onde = _arrasto ??
            r.posicao.value.inMilliseconds
                .toDouble()
                .clamp(0, total < 1 ? 1 : total)
                .toDouble();
        return Column(children: [
          SizedBox(
            height: 32,
            child: Slider(
              max: total < 1 ? 1 : total,
              value: total < 1 ? 0 : onde.clamp(0, total).toDouble(),
              semanticFormatterCallback: (x) =>
                  tempo(Duration(milliseconds: x.round())),
              onChanged:
                  total < 1 ? null : (x) => setState(() => _arrasto = x),
              onChangeEnd: (x) async {
                await r.seek(Duration(milliseconds: x.round()));
                if (mounted) setState(() => _arrasto = null);
              },
            ),
          ),
          Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text(tempo(Duration(milliseconds: onde.round())), style: letra),
            Text(tempo(r.duracao.value), style: letra),
          ]),
        ]);
      },
    );
  }
}

/// Seletor pequeno entre vídeo e áudio.
class _Modo extends StatelessWidget {
  const _Modo(this.r, this.c);

  final Reprodutor r;
  final Cores c;

  @override
  Widget build(BuildContext context) {
    final audio = r.modo.value == Modo.audio;
    Widget lado(IconData i, bool ativo) => AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          width: 34,
          height: 26,
          decoration: BoxDecoration(
              color: ativo ? c.trilho : Colors.transparent,
              borderRadius: BorderRadius.circular(13)),
          child: Icon(i, size: 17, color: ativo ? c.texto : c.textoSuave),
        );
    return Apertavel(
      onTap: () => r.trocarModo(audio ? Modo.video : Modo.audio),
      rotulo: audio ? 'Mudar para vídeo' : 'Mudar para só áudio',
      child: Container(
        padding: const EdgeInsets.all(3),
        decoration: BoxDecoration(
            color: c.elevada, borderRadius: BorderRadius.circular(16)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          lado(Icons.videocam_outlined, !audio),
          lado(Icons.headphones_rounded, audio),
        ]),
      ),
    );
  }
}

/// Mostra a qualidade e abre a escolha.
class _Qualidade extends StatelessWidget {
  const _Qualidade(this.r);

  final Reprodutor r;

  @override
  Widget build(BuildContext context) {
    final c = Cores.de(context);
    return ListenableBuilder(
      listenable: Listenable.merge(
          [r.qualidadeAtual, r.qualidadeEscolhida, r.qualidades]),
      builder: (context, _) {
        final q = r.qualidadeAtual.value;
        final texto = q == null
            ? 'Preparando vídeo'
            : r.qualidadeEscolhida.value == 0
                ? 'Automática, ${q}p'
                : '${q}p';
        final podeTrocar = r.qualidades.value.length > 1;
        return Center(
          child: Apertavel(
            onTap: podeTrocar ? () => _escolher(context) : null,
            rotulo: 'Qualidade: $texto',
            child: ExcludeSemantics(
              child: Container(
                height: 36,
                padding: const EdgeInsets.only(left: 16, right: 10),
                decoration: BoxDecoration(
                    color: c.elevada, borderRadius: BorderRadius.circular(18)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Text(texto,
                      style: Letras.detalhe
                          .copyWith(fontWeight: FontWeight.w600)),
                  Icon(Icons.keyboard_arrow_down_rounded,
                      size: 20,
                      color: podeTrocar ? c.textoSuave : Colors.transparent),
                ]),
              ),
            ),
          ),
        );
      },
    );
  }

  Future<void> _escolher(BuildContext context) {
    final ajustes = Anno.de(context).ajustes;
    return abrirFolha<void>(
      context,
      'Qualidade',
      Builder(
        builder: (context) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 6),
                  child: Text('Qualidade', style: Letras.folha)),
              Padding(
                  padding: const EdgeInsets.fromLTRB(6, 4, 6, 16),
                  child: Text(
                      'A automática começa baixa e sobe sozinha. A escolha '
                      'vale para os próximos vídeos.',
                      style: Letras.detalhe
                          .copyWith(color: Cores.de(context).textoSuave))),
              Wrap(spacing: 8, runSpacing: 8, children: [
                for (final a in [0, ...r.qualidades.value.reversed])
                  Etiqueta(
                      texto: a == 0 ? 'Automática' : '${a}p',
                      ativa: a == r.qualidadeEscolhida.value,
                      onTap: () {
                        Navigator.pop(context);
                        ajustes.qualidade = a;
                        r.mudarQualidade(a);
                      }),
              ]),
              const SizedBox(height: 6),
            ]),
      ),
    );
  }
}
