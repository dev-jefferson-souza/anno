import 'package:flutter/material.dart';

/// Aumenta ou diminui o app inteiro, como mudar a base do `rem` no CSS.
///
/// O conteúdo é montado numa tela maior (ou menor) e ajustado ao aparelho.
/// Por isso nenhuma tela precisa saber em que tamanho está.
class Escala extends StatelessWidget {
  const Escala({super.key, required this.fator, required this.child});

  final double fator;
  final Widget child;

  static double de(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_Fator>()?.fator ?? 1;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final tela = mq.size / fator;
    return _Fator(
      fator: fator,
      child: FittedBox(
        fit: BoxFit.fill,
        alignment: Alignment.topLeft,
        child: SizedBox.fromSize(
          size: tela,
          child: MediaQuery(
            data: mq.copyWith(
              size: tela,
              padding: mq.padding / fator,
              viewPadding: mq.viewPadding / fator,
              viewInsets: mq.viewInsets / fator,
              textScaler: mq.textScaler
                  .clamp(minScaleFactor: .9, maxScaleFactor: 1.3),
            ),
            child: child,
          ),
        ),
      ),
    );
  }
}

class _Fator extends InheritedWidget {
  const _Fator({required this.fator, required super.child});

  final double fator;

  @override
  bool updateShouldNotify(_Fator antigo) => antigo.fator != fator;
}
