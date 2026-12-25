import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:media_kit_video/media_kit_video.dart';

import '../dados/filtro_ano.dart';
import '../dados/fonte_de_videos.dart';
import '../diagnostico.dart';
import '../player/tocador.dart';

/// Tela provisória da Fase 1: prova que busca, som e imagem funcionam.
class TelaDeTeste extends StatefulWidget {
  const TelaDeTeste({super.key, required this.fonte, required this.tocador});

  final FonteDeVideos fonte;
  final Tocador tocador;

  @override
  State<TelaDeTeste> createState() => _TelaDeTesteState();
}

class _TelaDeTesteState extends State<TelaDeTeste> {
  final _termo = TextEditingController(text: 'xxxtentacion');
  int _ano = 2017;
  bool _somente = false;
  bool _buscando = false;
  String? _erro;
  List<ItemVideo> _itens = const [];
  int _pedido = 0;

  Tocador get _t => widget.tocador;

  @override
  void dispose() {
    _termo.dispose();
    super.dispose();
  }

  Future<void> _buscar() async {
    if (_termo.text.trim().isEmpty) return;
    FocusScope.of(context).unfocus();
    final meu = ++_pedido;
    setState(() {
      _buscando = true;
      _erro = null;
    });
    try {
      final r = await widget.fonte
          .buscar(_termo.text, Periodo(_ano, somente: _somente));
      if (!mounted || meu != _pedido) return;
      setState(() => _itens = r);
    } catch (e) {
      anotar('ERRO na busca: $e');
      if (mounted && meu == _pedido) setState(() => _erro = '$e');
    } finally {
      if (mounted && meu == _pedido) setState(() => _buscando = false);
    }
  }

  Future<void> _copiar() async {
    await Clipboard.setData(
        ClipboardData(text: linhasDeDiagnostico.value.join('\n')));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Diagnóstico copiado')));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: AppBar(
          backgroundColor: Colors.black,
          title: const Text('Anno, teste 1'),
          actions: [
            TextButton(
                onPressed: _copiar, child: const Text('Copiar diagnóstico')),
          ],
        ),
        body: SafeArea(
          child: Column(children: [
            _campos(),
            if (_buscando) const LinearProgressIndicator(),
            if (_erro != null)
              Padding(
                  padding: const EdgeInsets.all(16),
                  child: SelectableText('A busca falhou: $_erro')),
            Expanded(child: _lista()),
            _painel(),
          ]),
        ),
      );

  Widget _campos() => Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16),
        child: Column(children: [
          TextField(
            controller: _termo,
            textInputAction: TextInputAction.search,
            onSubmitted: (_) => _buscar(),
            decoration: InputDecoration(
              labelText: 'Buscar',
              suffixIcon: IconButton(
                  onPressed: _buscar,
                  tooltip: 'Buscar',
                  icon: const Icon(Icons.search)),
            ),
          ),
          Row(children: [
            DropdownButton<int>(
              value: _ano,
              items: [
                for (var a = DateTime.now().year; a >= 2005; a--)
                  DropdownMenuItem(value: a, child: Text('$a')),
              ],
              onChanged: (a) {
                setState(() => _ano = a!);
                _buscar();
              },
            ),
            const Spacer(),
            const Text('Só esse ano'),
            Switch(
              value: _somente,
              onChanged: (v) {
                setState(() => _somente = v);
                _buscar();
              },
            ),
          ]),
        ]),
      );

  Widget _lista() => ValueListenableBuilder(
        valueListenable: _t.atual,
        builder: (context, atual, _) => ListView.builder(
          itemCount: _itens.length,
          itemBuilder: (context, i) {
            final v = _itens[i];
            return ListTile(
              selected: v.id == atual?.id,
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: Image.network('${v.capa}',
                    width: 96,
                    height: 54,
                    fit: BoxFit.cover,
                    errorBuilder: (_, __, ___) =>
                        const SizedBox(width: 96, height: 54)),
              ),
              title:
                  Text(v.titulo, maxLines: 2, overflow: TextOverflow.ellipsis),
              subtitle: Text('${v.canal}\n${v.dataTexto ?? "sem data"}'),
              isThreeLine: true,
              onTap: () => _t.tocar(v, _itens),
            );
          },
        ),
      );

  Widget _painel() => ListenableBuilder(
        listenable:
            Listenable.merge([_t.atual, _t.modo, _t.carregando, _t.erro]),
        builder: (context, _) {
          final item = _t.atual.value;
          if (item == null) return const SizedBox.shrink();
          final video = _t.modo.value == Modo.video;
          return Material(
            color: const Color(0xFF1A1A1D),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (video)
                  SizedBox(
                    height: 190,
                    child: Video(
                      controller: _t.imagem,
                      controls: NoVideoControls,
                      pauseUponEnteringBackgroundMode: false,
                    ),
                  ),
                Text(item.titulo,
                    maxLines: 1, overflow: TextOverflow.ellipsis),
                if (_t.erro.value != null)
                  Text('Não tocou: ${_t.erro.value}',
                      maxLines: 4,
                      style: const TextStyle(color: Color(0xFFFF4A57))),
                if (_t.carregando.value) const LinearProgressIndicator(),
                _progresso(),
                Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: [
                      IconButton(
                          tooltip: 'Anterior',
                          onPressed: _t.skipToPrevious,
                          icon: const Icon(Icons.skip_previous)),
                      StreamBuilder(
                        stream: _t.player.stream.playing,
                        initialData: _t.player.state.playing,
                        builder: (context, s) => IconButton.filled(
                          tooltip: s.data! ? 'Pausar' : 'Tocar',
                          iconSize: 34,
                          onPressed: s.data! ? _t.pause : _t.play,
                          icon: Icon(
                              s.data! ? Icons.pause : Icons.play_arrow),
                        ),
                      ),
                      IconButton(
                          tooltip: 'Próximo',
                          onPressed: _t.skipToNext,
                          icon: const Icon(Icons.skip_next)),
                      TextButton(
                        onPressed: () =>
                            _t.trocarModo(video ? Modo.audio : Modo.video),
                        child: Text(video ? 'Só áudio' : 'Ver vídeo'),
                      ),
                    ]),
              ]),
            ),
          );
        },
      );

  Widget _progresso() => StreamBuilder(
        stream: _t.player.stream.position,
        builder: (context, s) {
          final total = _t.player.state.duration.inMilliseconds.toDouble();
          final onde = (s.data ?? Duration.zero).inMilliseconds.toDouble();
          return Slider(
            max: total <= 0 ? 1 : total,
            value: total <= 0 ? 0 : onde.clamp(0, total),
            onChanged: total <= 0
                ? null
                : (v) => _t.seek(Duration(milliseconds: v.round())),
          );
        },
      );
}
