/// O YouTube pediu para ir mais devagar.
///
/// É um [Error] de propósito: a biblioteca repete cinco vezes qualquer
/// [Exception], e insistir só aumenta o bloqueio.
class EmDescanso extends Error {
  EmDescanso(this.falta);

  final Duration falta;

  @override
  String toString() => 'EmDescanso: faltam ${falta.inSeconds} s';
}

/// Depois de uma recusa, para de pedir por um tempo. Cada recusa seguida
/// dobra a espera.
class Descanso {
  Descanso({DateTime Function()? agora}) : _agora = agora ?? DateTime.now;

  static const _primeiro = Duration(minutes: 1);
  static const _maior = Duration(minutes: 15);
  static const _cuidado = Duration(minutes: 5);

  final DateTime Function() _agora;
  DateTime? _ate;
  Duration _proximo = _primeiro;

  Duration get falta {
    final f = _ate?.difference(_agora()) ?? Duration.zero;
    return f.isNegative ? Duration.zero : f;
  }

  /// Logo depois de uma recusa, vale ir mais devagar.
  bool get delicado {
    final ate = _ate;
    return ate != null && _agora().difference(ate) < _cuidado;
  }

  /// Lança se ainda não é hora de pedir.
  void conferir() {
    if (falta > Duration.zero) throw EmDescanso(falta);
  }

  EmDescanso recusou() {
    // Pedidos que já estavam no ar caem juntos e contam como uma recusa só.
    if (falta == Duration.zero) {
      _ate = _agora().add(_proximo);
      final dobro = _proximo * 2;
      _proximo = dobro > _maior ? _maior : dobro;
    }
    return EmDescanso(falta);
  }

  void deuCerto() {
    if (falta == Duration.zero) _proximo = _primeiro;
  }

  /// A verificação do Google aparece como um redirecionamento sem fim.
  static bool ehRecusa(String erro) =>
      erro.contains('google_abuse') ||
      erro.contains('/sorry/') ||
      erro.contains('Redirect limit exceeded');
}
