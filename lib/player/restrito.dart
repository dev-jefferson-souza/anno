import 'dart:async';

import '../dados/fonte_de_videos.dart';

/// Espera alguns segundos após um vídeo restrito por idade e avança a fila.
///
/// Funciona mesmo com a tela apagada, porque o timer vive no serviço de áudio.
class PuloDeRestrito {
  PuloDeRestrito({this.espera = const Duration(seconds: 6)});

  final Duration espera;
  Timer? _timer;

  bool get agendado => _timer?.isActive ?? false;

  void agendar({
    required bool Function() vale,
    required Future<void> Function() pular,
  }) {
    cancelar();
    _timer = Timer(espera, () {
      _timer = null;
      if (!vale()) return;
      unawaited(pular());
    });
  }

  void cancelar() {
    _timer?.cancel();
    _timer = null;
  }
}

/// Troca um vídeo por outra versão na mesma posição da fila, sem duplicar.
List<ItemVideo> substituirNaFila(
  List<ItemVideo> fila,
  ItemVideo antigo,
  ItemVideo novo,
) {
  final i = fila.indexWhere((v) => v.id == antigo.id);
  if (i < 0) return [novo, ...fila.where((v) => v.id != novo.id)];
  final saida = <ItemVideo>[];
  for (var j = 0; j < fila.length; j++) {
    if (j == i) {
      saida.add(novo);
    } else if (fila[j].id != novo.id) {
      saida.add(fila[j]);
    }
  }
  return saida;
}
