import 'dart:convert';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;

/// Pedaço do vídeo que não é música: silêncio, conversa, encenação.
class Trecho {
  const Trecho(this.de, this.ate);

  final Duration de;
  final Duration ate;
}

/// Onde pular em uma faixa. Cada trecho pula uma vez só, para a pessoa poder
/// voltar e ouvir.
class Saltos {
  Saltos(List<Trecho> trechos)
      : _faltam = [...trechos]..sort((a, b) => a.de.compareTo(b.de));

  final List<Trecho> _faltam;

  /// Para onde ir se [p] caiu num trecho sem música.
  Duration? destino(Duration p) {
    for (final t in _faltam) {
      // Perto do fim do trecho não compensa cortar o som.
      if (p >= t.de && p < t.ate - const Duration(milliseconds: 700)) {
        _faltam.remove(t);
        // Trechos colados viram um pulo só.
        return destino(t.ate) ?? t.ate;
      }
    }
    return null;
  }
}

/// Trechos marcados por voluntários no SponsorBlock.
///
/// Só vão os quatro primeiros caracteres do resumo do id. O serviço devolve
/// todos os vídeos que começam assim, e o certo é escolhido aqui.
class SponsorBlock {
  SponsorBlock([http.Client? cliente]) : _cliente = cliente ?? http.Client();

  final http.Client _cliente;

  Future<List<Trecho>> semMusica(String id) async {
    final resumo = '${sha256.convert(utf8.encode(id))}'.substring(0, 4);
    final r = await _cliente
        .get(Uri.https('sponsor.ajay.app', '/api/skipSegments/$resumo', {
          'category': 'music_offtopic',
          'actionType': 'skip',
        }))
        .timeout(const Duration(seconds: 5));
    // Sem nada marcado, a resposta é 404.
    if (r.statusCode != 200) return const [];
    return ler(jsonDecode(r.body), id);
  }

  static List<Trecho> ler(Object? resposta, String id) => [
        if (resposta is List)
          for (final v in resposta)
            if (v is Map && v['videoID'] == id && v['segments'] is List)
              for (final s in v['segments'] as List)
                if (s
                    case {
                      'category': 'music_offtopic',
                      'segment': [final num de, final num ate]
                    } when ate > de)
                  Trecho(_segundos(de), _segundos(ate)),
      ];

  static Duration _segundos(num s) =>
      Duration(milliseconds: (s * 1000).round());
}
