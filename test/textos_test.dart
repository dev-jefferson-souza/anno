import 'package:flutter_test/flutter_test.dart';
import 'package:videos/dados/categorias.dart';
import 'package:videos/dados/textos.dart';

import 'apoio.dart';

void main() {
  test('data em português', () {
    expect(dataEmPortugues('9 years ago'), 'há 9 anos');
    expect(dataEmPortugues('1 month ago (edited)'), 'há 1 mês');
    expect(dataEmPortugues('Streamed 2 days ago'), 'há 2 dias');
    expect(dataEmPortugues('9y ago'), 'há 9 anos');
    expect(dataEmPortugues('Streamed 3mo ago'), 'há 3 meses');
    expect(dataEmPortugues('5m ago'), 'há 5 minutos');
    expect(dataEmPortugues(null), isNull);
  });

  test('lê a duração', () {
    expect(lerDuracao('3:05'), const Duration(minutes: 3, seconds: 5));
    expect(lerDuracao('1:02:03'),
        const Duration(hours: 1, minutes: 2, seconds: 3));
    expect(lerDuracao('SHORTS'), isNull);
    expect(lerDuracao(''), isNull);
  });

  test('lê visualizações', () {
    expect(lerVistas('1,2 mi de visualizações'), 1200000);
    expect(lerVistas('45 mil visualizações'), 45000);
    expect(lerVistas('3.4M views'), 3400000);
    expect(lerVistas('182.240.977 visualizações'), 182240977);
    expect(lerVistas('Canal qualquer'), isNull);
  });

  test('tempo', () {
    expect(tempo(const Duration(seconds: 65)), '1:05');
    expect(tempo(const Duration(hours: 1, minutes: 2, seconds: 3)), '1:02:03');
  });

  test('reconhece música pelo título ou canal', () {
    expect(pareceMusica(item(1, 'X - Y (Official Music Video)')), isTrue);
    expect(pareceMusica(item(1, 'Faixa', 'Artista - Topic')), isTrue);
    expect(pareceMusica(item(1, 'Faixa', 'ArtistaVEVO')), isTrue);
    expect(pareceMusica(item(1, 'Minecraft: a primeira noite')), isFalse);
  });

  test('categorias sem repetição e termo com o ano', () {
    final ids = {for (final c in categoriasPadrao) c.id};
    expect(ids.length, categoriasPadrao.length);
    expect(categoriasPadrao.first.termoPara(2017, 0), 'clipe oficial 2017');
  });
}
