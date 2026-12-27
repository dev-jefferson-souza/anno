import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../dados/fonte_de_videos.dart';
import '../dados/textos.dart';
import '../diagnostico.dart';
import '../estado/anno.dart';
import '../estado/guardado.dart';
import '../player/reprodutor.dart';
import '../recomendar/recomendador.dart';
import '../telas/playlists.dart';
import '../tema/tema.dart';
import 'basicos.dart';
import 'capa.dart';
import 'movimento.dart';
import 'ritmo.dart';

String detalhesDe(ItemVideo v) {
  final quando = dataEmPortugues(v.dataTexto);
  return quando == null ? v.canal : '${v.canal}, $quando';
}

Future<void> abrirNoYoutube(String id) =>
    launchUrl(Uri.parse('https://www.youtube.com/watch?v=$id'),
        mode: LaunchMode.externalApplication);

/// Abre o menu de compartilhar do celular, com o link do vídeo.
Future<void> compartilhar(ItemVideo v) => SharePlus.instance.share(ShareParams(
    text: '${v.titulo}\nhttps://youtu.be/${v.id}', subject: v.titulo));

class LinhaDeVideo extends StatelessWidget {
  const LinhaDeVideo(this.video,
      {super.key,
      required this.onTap,
      this.compacta = false,
      this.naPlaylist,
      this.segurar = true});

  final ItemVideo video;
  final VoidCallback onTap;
  final bool compacta;

  /// Dentro de uma playlist, segurar oferece tirar dela.
  final String? naPlaylist;

  /// `false` quando a lista em volta já cuida de quem segura.
  final bool segurar;

  @override
  Widget build(BuildContext context) {
    final c = Cores.de(context);
    final largura = compacta ? 104.0 : 138.0;
    return Apertavel(
      onTap: onTap,
      onLongPress: segurar
          ? () => abrirOpcoes(context, video, naPlaylist: naPlaylist)
          : null,
      garantirToque: false,
      child: Padding(
        padding: EdgeInsets.symmetric(
            horizontal: compacta ? 24 : Medidas.margem, vertical: 7),
        child: Row(children: [
          SizedBox(
            width: largura,
            height: largura * 9 / 16 + 2,
            child: Stack(fit: StackFit.expand, children: [
              Capa(video, canto: compacta ? 16 : Medidas.cantoMenor),
              _TocandoAgora(video),
              if (video.duracao != null)
                Positioned(
                  right: 6,
                  bottom: 6,
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                        color: const Color(0xC7000000),
                        borderRadius: BorderRadius.circular(8)),
                    child: Text(tempo(video.duracao!),
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 11,
                            fontWeight: FontWeight.w600)),
                  ),
                ),
            ]),
          ),
          const SizedBox(width: Medidas.vao),
          Expanded(
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(video.titulo,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: Letras.item),
                  const SizedBox(height: 3),
                  Text(detalhesDe(video),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: Letras.detalhe.copyWith(color: c.textoSuave)),
                ]),
          ),
        ]),
      ),
    );
  }
}

/// Cartão quadrado da área "Para ouvir".
class CartaoDeMusica extends StatelessWidget {
  const CartaoDeMusica(this.video, {super.key, required this.onTap});

  final ItemVideo video;
  final VoidCallback onTap;

  static const largura = 146.0;

  @override
  Widget build(BuildContext context) {
    final c = Cores.de(context);
    return Apertavel(
      onTap: onTap,
      onLongPress: () => abrirOpcoes(context, video),
      garantirToque: false,
      child: SizedBox(
        width: largura,
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Container(
            width: largura,
            height: largura,
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(Medidas.canto),
                boxShadow: sombraDeCapa(c)),
            child: Capa(video, canto: Medidas.canto),
          ),
          const SizedBox(height: 12),
          Text(video.titulo,
              maxLines: 2, overflow: TextOverflow.ellipsis, style: Letras.item),
          const SizedBox(height: 2),
          Text(video.canal,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: Letras.detalhe.copyWith(color: c.textoSuave)),
        ]),
      ),
    );
  }
}

class CartaoDeDestaque extends StatelessWidget {
  const CartaoDeDestaque(this.video, {super.key, required this.onTap});

  final ItemVideo video;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(horizontal: Medidas.margem),
        child: Apertavel(
          onTap: onTap,
          onLongPress: () => abrirOpcoes(context, video),
          garantirToque: false,
          child: Container(
            height: 252,
            decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(Medidas.cantoGrande),
                boxShadow: sombraDeCapa(Cores.de(context))),
            child: Stack(fit: StackFit.expand, children: [
              Capa(video, grande: true, canto: Medidas.cantoGrande),
              DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(Medidas.cantoGrande),
                  gradient: const LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      stops: [.34, 1],
                      colors: [Color(0x00000000), Color(0xD6000000)]),
                ),
              ),
              Positioned(
                left: 20,
                right: 18,
                bottom: 18,
                child:
                    Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                  Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(video.titulo,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: Letras.secao
                                  .copyWith(color: Colors.white, height: 1.18)),
                          const SizedBox(height: 5),
                          Text(detalhesDe(video),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: Letras.detalhe
                                  .copyWith(color: const Color(0xFFE2E2E4))),
                        ]),
                  ),
                  const SizedBox(width: 14),
                  Container(
                    width: 54,
                    height: 54,
                    decoration: const BoxDecoration(
                        color: Colors.white, shape: BoxShape.circle),
                    child: const Icon(Icons.play_arrow_rounded,
                        color: Color(0xFF111111), size: 32),
                  ),
                ]),
              ),
            ]),
          ),
        ),
      );
}

/// Fecha o player, se estiver aberto, e mostra o canal.
Future<void> abrirCanal(Anno anno, NavigatorState tela, ItemVideo v) async {
  var canal = v.canalId == null ? null : (id: v.canalId!, nome: v.canal);
  if (canal == null) {
    try {
      canal = await anno.catalogo.donoDe(v);
    } catch (e) {
      anotar('Achar o canal de ${v.id} falhou: $e');
    }
  }
  if (canal == null) return;
  if (tela.mounted) tela.popUntil((r) => r.isFirst);
  anno.canal.value = canal;
}

/// Segurar um vídeo abre isto.
Future<void> abrirOpcoes(BuildContext context, ItemVideo v,
    {String? naPlaylist}) {
  final anno = Anno.de(context);
  final favorito = anno.biblioteca.ehFavorito(v.id);
  final quem = Recomendador.quemFez(v);
  // Guardado antes: o contexto da folha morre junto com ela.
  final tela = Navigator.of(context);
  return abrirFolha<void>(
    context,
    'Opções',
    Builder(
      builder: (context) {
        void fechar(VoidCallback f) {
          Navigator.pop(context);
          f();
        }

        return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 10),
                child: Text(v.titulo,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: Letras.secao),
              ),
              _Opcao(
                  favorito
                      ? Icons.favorite_rounded
                      : Icons.favorite_border_rounded,
                  favorito ? 'Tirar dos favoritos' : 'Favoritar',
                  () => fechar(() => anno.biblioteca.alternarFavorito(v))),
              _Opcao(
                  Icons.playlist_add_rounded,
                  'Adicionar à playlist',
                  () => fechar(
                      () => unawaited(adicionarAPlaylist(tela.context, v)))),
              if (naPlaylist != null)
                _Opcao(
                    Icons.playlist_remove_rounded,
                    'Tirar desta playlist',
                    () => fechar(() =>
                        anno.biblioteca.alternarNaPlaylist(naPlaylist, v))),
              if (anno.reprodutor.atual.value != null)
                _Opcao(Icons.queue_play_next_rounded, 'Tocar a seguir',
                    () => fechar(() => anno.reprodutor.tocarASeguir(v))),
              _Opcao(Icons.share_rounded, 'Compartilhar',
                  () => fechar(() => unawaited(compartilhar(v)))),
              _Opcao(Icons.account_circle_outlined, 'Ver ${v.canal}',
                  () => fechar(() => unawaited(abrirCanal(anno, tela, v)))),
              _Opcao(Icons.not_interested_rounded, 'Não quero ver isso',
                  () => fechar(() => _naoQueroVer(tela.context, anno, v))),
              _Opcao(Icons.open_in_new_rounded, 'Abrir no YouTube',
                  () => fechar(() => abrirNoYoutube(v.id))),
              const SizedBox(height: 10),
              Escolha<int>(
                opcoes: const [1, -1],
                valor: anno.biblioteca.gostoDe(quem),
                nome: (x) => x > 0 ? 'Mais assim' : 'Menos assim',
                aoEscolher: (x) => fechar(() {
                  final desfaz = anno.biblioteca.gostoDe(quem) == x;
                  anno.biblioteca.mudarGosto(quem, desfaz ? 0 : x);
                  avisar(
                      tela.context,
                      desfaz
                          ? '$quem voltou ao normal'
                          : 'Vou mostrar ${x > 0 ? 'mais' : 'menos'} $quem');
                }),
              ),
            ]);
      },
    ),
  );
}

/// Sai das recomendações e do que ainda vai tocar. O que está tocando termina.
void _naoQueroVer(BuildContext context, Anno anno, ItemVideo v) {
  final r = anno.reprodutor;
  final onde = proximos(r).indexWhere((x) => x.id == v.id);
  if (onde >= 0) {
    r.mudarProximos([
      for (final x in proximos(r))
        if (x.id != v.id) x
    ]);
  }
  anno.biblioteca.esconder(v.id);
  avisar(context, 'Fora das recomendações', acao: 'Desfazer', aoAgir: () {
    anno.biblioteca.mostrarDeNovo(v.id);
    final agora = proximos(r);
    if (onde < 0 || r.fila.value.any((x) => x.id == v.id)) return;
    r.mudarProximos([...agora]..insert(min(onde, agora.length), v));
  });
}

/// A linha encolhe até sumir quando a pessoa não quer mais ver o vídeo, e
/// volta ao mesmo lugar se ela desfizer.
class SaiSeEsconder extends StatefulWidget {
  const SaiSeEsconder(this.video, {super.key, required this.child});

  final ItemVideo video;
  final Widget child;

  @override
  State<SaiSeEsconder> createState() => _SaiSeEsconderState();
}

class _SaiSeEsconderState extends State<SaiSeEsconder>
    with SingleTickerProviderStateMixin {
  late final _tamanho = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 280));
  Biblioteca? _biblioteca;

  double get _alvo => _biblioteca!.escondido(widget.video.id) ? 0 : 1;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final b = Anno.de(context).biblioteca;
    if (b == _biblioteca) return;
    _biblioteca?.removeListener(_conferir);
    _biblioteca = b..addListener(_conferir);
    _tamanho.value = _alvo;
  }

  @override
  void didUpdateWidget(SaiSeEsconder antigo) {
    super.didUpdateWidget(antigo);
    if (antigo.video.id != widget.video.id) _tamanho.value = _alvo;
  }

  void _conferir() {
    if (MediaQuery.disableAnimationsOf(context)) {
      _tamanho.value = _alvo;
    } else {
      unawaited(_tamanho.animateTo(_alvo, curve: Movimento.curva));
    }
  }

  @override
  void dispose() {
    _biblioteca?.removeListener(_conferir);
    _tamanho.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
        animation: _tamanho,
        child: widget.child,
        builder: (context, filho) => switch (_tamanho.value) {
          0 => const SizedBox.shrink(),
          final t => ClipRect(
              clipBehavior: t == 1 ? Clip.none : Clip.hardEdge,
              child: Align(
                alignment: Alignment.topCenter,
                heightFactor: t,
                child: Opacity(opacity: t, child: filho),
              ),
            ),
        },
      );
}

class _Opcao extends StatelessWidget {
  const _Opcao(this.icone, this.texto, this.onTap);

  final IconData icone;
  final String texto;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Apertavel(
        onTap: onTap,
        garantirToque: false,
        child: SizedBox(
          height: 52,
          child: Row(children: [
            const SizedBox(width: 6),
            Icon(icone, size: 24),
            const SizedBox(width: 16),
            Expanded(
                child: Text(texto,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: Letras.botao)),
          ]),
        ),
      );
}

/// Barrinhas por cima da capa do que está tocando.
class _TocandoAgora extends StatelessWidget {
  const _TocandoAgora(this.video);

  final ItemVideo video;

  @override
  Widget build(BuildContext context) {
    final r = Anno.de(context).reprodutor;
    return ListenableBuilder(
      listenable: Listenable.merge([r.atual, r.tocando]),
      builder: (context, _) => r.atual.value?.id != video.id
          ? const SizedBox.shrink()
          : DecoratedBox(
              decoration: BoxDecoration(
                  color: const Color(0x8C000000),
                  borderRadius: BorderRadius.circular(Medidas.cantoMenor)),
              child: Center(child: _Barrinhas(viva: r.tocando.value)),
            ),
    );
  }
}

class _Barrinhas extends StatelessWidget {
  const _Barrinhas({required this.viva});

  final bool viva;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Tocando agora',
        child: SizedBox(
          height: 20,
          // Só as barrinhas são redesenhadas, e não a linha inteira.
          child: RepaintBoundary(
            child: Ritmo(
              volta: const Duration(milliseconds: 1600),
              ligado: viva,
              builder: (context, x, _) => Row(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (var i = 0; i < 4; i++)
                    Container(
                      width: 3.5,
                      height: 8 +
                          11 * sin((x * (1 + i % 2) + i * .23) * 2 * pi).abs(),
                      margin: const EdgeInsets.symmetric(horizontal: 1.5),
                      decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(2)),
                    ),
                ],
              ),
            ),
          ),
        ),
      );
}
