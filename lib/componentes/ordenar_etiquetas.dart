import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../tema/tema.dart';
import 'basicos.dart';

/// Etiquetas que mudam de lugar segurando e arrastando.
///
/// Usa a posição dentro do próprio quadro, e não da tela, para funcionar em
/// qualquer tamanho de elementos.
class EtiquetasOrdenaveis extends StatefulWidget {
  const EtiquetasOrdenaveis({
    super.key,
    required this.itens,
    required this.aoTocar,
    required this.aoOrdenar,
  });

  /// Identificador e nome, na ordem atual.
  final List<({String id, String nome})> itens;
  final ValueChanged<String> aoTocar;
  final ValueChanged<List<String>> aoOrdenar;

  @override
  State<EtiquetasOrdenaveis> createState() => _EtiquetasOrdenaveisState();
}

class _EtiquetasOrdenaveisState extends State<EtiquetasOrdenaveis> {
  final _quadro = GlobalKey();
  final _chaves = <String, GlobalKey>{};
  late List<String> _ordem = _daTela();
  String? _levando;
  Offset _dedo = Offset.zero;
  Offset _pega = Offset.zero;

  List<String> _daTela() => [for (final x in widget.itens) x.id];

  @override
  void didUpdateWidget(EtiquetasOrdenaveis antigo) {
    super.didUpdateWidget(antigo);
    if (_levando == null) _ordem = _daTela();
  }

  RenderBox get _caixa =>
      _quadro.currentContext!.findRenderObject()! as RenderBox;

  Rect? _lugar(String id) {
    final r = _chaves[id]?.currentContext?.findRenderObject() as RenderBox?;
    if (r == null) return null;
    return r.localToGlobal(Offset.zero, ancestor: _caixa) & r.size;
  }

  void _pegar(String id, Offset global) {
    final p = _caixa.globalToLocal(global);
    HapticFeedback.mediumImpact();
    setState(() {
      _levando = id;
      _dedo = p;
      _pega = p - (_lugar(id)?.topLeft ?? p);
    });
  }

  void _levar(Offset global) {
    final p = _caixa.globalToLocal(global);
    final id = _levando;
    if (id == null) return;
    String? alvo;
    for (final x in _ordem) {
      if (x != id && (_lugar(x)?.contains(p) ?? false)) alvo = x;
    }
    setState(() {
      _dedo = p;
      if (alvo != null) {
        final para = _ordem.indexOf(alvo);
        _ordem = [..._ordem]
          ..remove(id)
          ..insert(para, id);
        HapticFeedback.selectionClick();
      }
    });
  }

  void _soltar() {
    if (_levando == null) return;
    setState(() => _levando = null);
    widget.aoOrdenar(_ordem);
  }

  void _andar(String id, int passo) {
    final de = _ordem.indexOf(id);
    final para = de + passo;
    if (para < 0 || para >= _ordem.length) return;
    setState(() => _ordem = [..._ordem]
      ..removeAt(de)
      ..insert(para, id));
    widget.aoOrdenar(_ordem);
  }

  @override
  Widget build(BuildContext context) {
    final nomes = {for (final x in widget.itens) x.id: x.nome};
    final levando = _levando;
    return Stack(clipBehavior: Clip.none, children: [
      SizedBox(
        key: _quadro,
        width: double.infinity,
        child: Wrap(spacing: 8, runSpacing: 8, children: [
          for (final id in _ordem)
            if (nomes[id] != null)
              // Quem não arrasta muda a ordem pelo leitor de tela.
              MergeSemantics(
                  child: Semantics(
                customSemanticsActions: {
                  const CustomSemanticsAction(label: 'Mover para antes'): () =>
                      _andar(id, -1),
                  const CustomSemanticsAction(label: 'Mover para depois'): () =>
                      _andar(id, 1),
                },
                child: GestureDetector(
                  key: _chaves.putIfAbsent(id, GlobalKey.new),
                  excludeFromSemantics: true,
                  onLongPressStart: (d) => _pegar(id, d.globalPosition),
                  onLongPressMoveUpdate: (d) => _levar(d.globalPosition),
                  onLongPressEnd: (_) => _soltar(),
                  onLongPressCancel: _soltar,
                  child: Opacity(
                    opacity: id == levando ? .22 : 1,
                    child: Etiqueta(
                      texto: nomes[id]!,
                      ativa: true,
                      onTap: () => widget.aoTocar(id),
                    ),
                  ),
                ),
              )),
        ]),
      ),
      if (levando != null && nomes[levando] != null)
        Positioned(
          left: _dedo.dx - _pega.dx,
          top: _dedo.dy - _pega.dy,
          child: IgnorePointer(
            child: ExcludeSemantics(
              child: Transform.scale(
                scale: 1.08,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(24),
                      boxShadow: sombraAlta(Cores.de(context))),
                  child: Etiqueta(
                      texto: nomes[levando]!, ativa: true, onTap: () {}),
                ),
              ),
            ),
          ),
        ),
    ]);
  }
}
