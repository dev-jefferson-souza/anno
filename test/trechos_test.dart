import 'package:flutter_test/flutter_test.dart';
import 'package:videos/dados/descanso.dart';
import 'package:videos/player/trechos.dart';

Duration s(num x) => Duration(milliseconds: (x * 1000).round());

void main() {
  test('pula cada trecho uma vez, e junta os colados', () {
    final saltos = Saltos([
      Trecho(s(200), s(230)),
      Trecho(s(0), s(12.5)),
      Trecho(s(12), s(20)),
    ]);
    expect(saltos.destino(Duration.zero), s(20));
    expect(saltos.destino(s(5)), isNull,
        reason: 'a pessoa voltou de propósito');
    expect(saltos.destino(s(100)), isNull);
    expect(saltos.destino(s(201)), s(230));
  });

  test('no finzinho do trecho não corta', () {
    expect(Saltos([Trecho(s(0), s(10))]).destino(s(9.5)), isNull);
  });

  test('lê só o vídeo certo e só o que não é música', () {
    final r = SponsorBlock.ler([
      {
        'videoID': 'outro',
        'segments': [
          {
            'category': 'music_offtopic',
            'segment': [0, 99]
          }
        ]
      },
      {
        'videoID': 'meu',
        'segments': [
          {
            'category': 'music_offtopic',
            'segment': [0, 14.25]
          },
          {
            'category': 'sponsor',
            'segment': [30, 40]
          },
        ]
      },
    ], 'meu');
    expect(r.single.ate, s(14.25));
    expect(SponsorBlock.ler('Not Found', 'meu'), isEmpty);
  });

  test('recusado, espera, e cada recusa seguida dobra', () {
    var agora = DateTime(2026);
    final d = Descanso(agora: () => agora)..conferir();
    expect(d.recusou().falta, const Duration(minutes: 1));
    expect(d.recusou().falta, const Duration(minutes: 1));
    expect(d.conferir, throwsA(isA<EmDescanso>()));
    agora = agora.add(const Duration(seconds: 61));
    d.conferir();
    expect(d.recusou().falta, const Duration(minutes: 2));
    agora = agora.add(const Duration(minutes: 3));
    d
      ..conferir()
      ..deuCerto();
    expect(d.recusou().falta, const Duration(minutes: 1));
  });
}
