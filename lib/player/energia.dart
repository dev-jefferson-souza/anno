import 'dart:async';

import 'package:flutter/services.dart';

import '../diagnostico.dart';

/// Depois de um tempo pausado, deixa o processador dormir. A notificação e o
/// serviço continuam, então voltar a tocar funciona igual.
class Energia {
  static const _canal = MethodChannel('anno/energia');

  /// Uma pausa curta não muda nada.
  static const _espera = Duration(minutes: 1);

  Timer? _timer;

  /// [podeDormir] é conferido na hora: uma ligação pausa e depois volta
  /// sozinha, e aí o processador precisa estar acordado.
  void mudou({required bool tocando, required bool Function() podeDormir}) {
    _timer?.cancel();
    if (tocando) return;
    _timer = Timer(_espera, () async {
      if (!podeDormir()) return;
      try {
        final r = await _canal.invokeMethod<String>('descansar');
        anotar('Pausado há um tempo, processador: $r');
      } on MissingPluginException {
        // iPhone e testes não têm esta parte.
      }
    });
  }
}

/// O que o sistema já sabe da posição. Ele mesmo soma o tempo, então só
/// precisa de aviso novo quando a conta dele sairia errada.
class PosicaoAvisada {
  PosicaoAvisada({DateTime Function()? agora}) : _agora = agora ?? DateTime.now;

  static const _tolerancia = Duration(milliseconds: 1500);

  final DateTime Function() _agora;
  Duration _onde = Duration.zero;
  DateTime? _quando;
  double _ritmo = 0;

  void avisou(Duration onde, {required bool tocando, required double ritmo}) {
    _onde = onde;
    _quando = _agora();
    _ritmo = tocando ? ritmo : 0;
  }

  bool erraria(Duration real) {
    final q = _quando;
    if (q == null) return true;
    return (real - (_onde + _agora().difference(q) * _ritmo)).abs() >
        _tolerancia;
  }
}
