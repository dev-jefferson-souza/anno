import 'dart:async';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';

import '../tema/tema.dart';
import 'basicos.dart';

/// Lista de altura fixa com alça para arrastar. Rola sozinha nas pontas.
class ListaOrdenavel<T> extends StatefulWidget {
  const ListaOrdenavel({
    super.key,
    required this.itens,
    required this.id,
    required this.altura,
    required this.linha,
    required this.aoMover,
    required this.nome,
    this.topo,
    this.padding = EdgeInsets.zero,
    this.depois = const [],
    this.beira = Medidas.reservaDoDock,
    this.aoSegurar,
  });

  final List<T> itens;
  final Object Function(T) id;
  final double altura;
  final Widget Function(T) linha;
  final void Function(int de, int para) aoMover;
  final String Function(T) nome;
  final Widget? topo;
  final EdgeInsets padding;

  /// O que vem embaixo, na mesma rolagem.
  final List<Widget> depois;

  /// Altura embaixo em que arrastar faz a lista andar.
  final double beira;

  /// Com isto, segurar a linha também arrasta. É chamado quando a pessoa
  /// segura e solta sem sair do lugar.
  final void Function(T)? aoSegurar;

  @override
  State<ListaOrdenavel<T>> createState() => _ListaOrdenavelState<T>();
}

class _ListaOrdenavelState<T> extends State<ListaOrdenavel<T>> {
  final _rolagem = ScrollController();
  final _quadro = GlobalKey();
  int? _de;
  int _para = 0;
  double _anda = 0;
  double _dedo = 0;
  Timer? _borda;

  /// Segurou e saiu do lugar. Senão, era para ver as opções.
  bool _andou = false;

  /// A fila pode mudar no meio do arraste, quando a música acaba.
  @override
  void didUpdateWidget(ListaOrdenavel<T> antiga) {
    super.didUpdateWidget(antiga);
    final de = _de;
    if (de == null) return;
    if (de >= widget.itens.length ||
        widget.id(widget.itens[de]) != widget.id(antiga.itens[de])) {
      _borda?.cancel();
      _de = null;
      _anda = 0;
    }
  }

  @override
  void dispose() {
    _borda?.cancel();
    _rolagem.dispose();
    super.dispose();
  }

  void _pegar(int i, Offset dedo) {
    HapticFeedback.mediumImpact();
    _dedo = dedo.dy;
    setState(() {
      _de = _para = i;
      _anda = 0;
    });
    _borda?.cancel();
    _borda = Timer.periodic(
        const Duration(milliseconds: 16), (_) => _rolarNaBorda());
  }

  void _levar(Offset dedo) {
    if (_de == null) return;
    final dy = dedo.dy - _dedo;
    _dedo = dedo.dy;
    _mexer(dy);
  }

  void _mexer(double dy) => setState(() {
        final de = _de!;
        _anda = (_anda + dy)
            .clamp(-de * widget.altura,
                (widget.itens.length - 1 - de) * widget.altura)
            .toDouble();
        final novo = de + (_anda / widget.altura).round();
        if (novo != _para) {
          _para = novo;
          HapticFeedback.selectionClick();
        }
      });

  /// Perto da borda, a lista anda e o item vai junto.
  void _rolarNaBorda() {
    final caixa = _quadro.currentContext?.findRenderObject() as RenderBox?;
    if (caixa == null || _de == null || !_rolagem.hasClients) return;
    final y = caixa.globalToLocal(Offset(0, _dedo)).dy;
    final passo = y < min(70, caixa.size.height * .2)
        ? -9.0
        : (y > caixa.size.height - widget.beira ? 9.0 : 0.0);
    if (passo == 0) return;
    final p = _rolagem.position;
    final antes = p.pixels;
    _rolagem.jumpTo(
        (antes + passo).clamp(p.minScrollExtent, p.maxScrollExtent).toDouble());
    _mexer(p.pixels - antes);
  }

  void _soltar() {
    _borda?.cancel();
    final de = _de;
    if (de == null) return;
    final para = _para;
    setState(() {
      _de = null;
      _anda = 0;
    });
    if (para != de) widget.aoMover(de, para);
  }

  /// Quanto os vizinhos cedem para abrir espaço.
  double _cede(int i) {
    final de = _de;
    if (de == null || i == de) return 0;
    if (de < i && i <= _para) return -widget.altura;
    if (_para <= i && i < de) return widget.altura;
    return 0;
  }

  Widget _segurar(int i, T x) {
    final aoSegurar = widget.aoSegurar;
    if (aoSegurar == null) return widget.linha(x);
    return GestureDetector(
      excludeFromSemantics: true,
      onLongPressStart: (d) {
        _andou = false;
        _pegar(i, d.globalPosition);
      },
      onLongPressMoveUpdate: (d) {
        if (d.offsetFromOrigin.dy.abs() > 8) _andou = true;
        if (_andou) _levar(d.globalPosition);
      },
      onLongPressEnd: (_) {
        _soltar();
        if (!_andou) aoSegurar(x);
      },
      onLongPressCancel: _soltar,
      child: widget.linha(x),
    );
  }

  @override
  Widget build(BuildContext context) {
    final c = Cores.de(context);
    return CustomScrollView(
      key: _quadro,
      controller: _rolagem,
      slivers: [
        if (widget.topo != null) SliverToBoxAdapter(child: widget.topo),
        SliverPadding(
          padding: widget.padding,
          sliver: SliverFixedExtentList.builder(
            itemExtent: widget.altura,
            itemCount: widget.itens.length,
            itemBuilder: (context, i) {
              final x = widget.itens[i];
              final este = i == _de;
              final linha = Row(children: [
                Expanded(child: _segurar(i, x)),
                Semantics(
                  container: true,
                  label: 'Mover ${widget.nome(x)}',
                  customSemanticsActions: {
                    if (i > 0)
                      const CustomSemanticsAction(label: 'Subir'): () =>
                          widget.aoMover(i, i - 1),
                    if (i < widget.itens.length - 1)
                      const CustomSemanticsAction(label: 'Descer'): () =>
                          widget.aoMover(i, i + 1),
                    if (widget.aoSegurar != null)
                      const CustomSemanticsAction(label: 'Opções'): () =>
                          widget.aoSegurar!(x),
                  },
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    excludeFromSemantics: true,
                    onVerticalDragStart: (d) {
                      _pegar(i, d.globalPosition);
                    },
                    onVerticalDragUpdate: (d) => _levar(d.globalPosition),
                    onVerticalDragEnd: (_) => _soltar(),
                    onVerticalDragCancel: _soltar,
                    child: SizedBox(
                      width: 52,
                      height: double.infinity,
                      child:
                          Icon(Icons.drag_handle_rounded, color: c.textoSuave),
                    ),
                  ),
                ),
              ]);
              return AnimatedContainer(
                key: ValueKey(widget.id(x)),
                duration: _de == null || este
                    ? Duration.zero
                    : const Duration(milliseconds: 200),
                curve: Movimento.curva,
                transform:
                    Matrix4.translationValues(0, este ? _anda : _cede(i), 0),
                margin: EdgeInsets.symmetric(horizontal: este ? 8 : 0),
                decoration: BoxDecoration(
                  color: este ? c.elevada : null,
                  borderRadius: BorderRadius.circular(Medidas.canto),
                  boxShadow: este ? sombraAlta(c) : null,
                ),
                child: linha,
              );
            },
          ),
        ),
        ...widget.depois,
      ],
    );
  }
}
