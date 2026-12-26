import 'package:flutter_test/flutter_test.dart';
import 'package:videos/dados/filtro_ano.dart';

void main() {
  final natal = DateTime.utc(2026, 12, 25);

  test('até 2017 inclui o último dia e exclui o seguinte', () {
    const p = Periodo(2017);
    expect(p.contem(DateTime.utc(2017, 12, 31, 23, 59)), isTrue);
    expect(p.contem(DateTime.utc(2018)), isFalse);
    expect(p.contem(DateTime.utc(2006)), isTrue);
  });

  test('só 2017 corta dos dois lados', () {
    const p = Periodo(2017, somente: true);
    expect(p.contem(DateTime.utc(2016, 12, 31)), isFalse);
    expect(p.contem(DateTime.utc(2017)), isTrue);
    expect(p.contem(DateTime.utc(2018)), isFalse);
  });

  test('a busca leva o período', () {
    expect(const Periodo(2017).aplicarNaBusca(' lil skies '),
        'lil skies before:2018-01-01');
    expect(const Periodo(2017, somente: true).aplicarNaBusca('x'),
        'x before:2018-01-01 after:2016-12-31');
  });

  test('data relativa longe da virada decide sozinha', () {
    const p = Periodo(2017);
    expect(p.decidir('9 years ago', natal), Decisao.dentro);
    expect(p.decidir('Streamed 12 years ago', natal), Decisao.dentro);
    expect(p.decidir('9y ago', natal), Decisao.dentro);
    expect(p.decidir('3y ago', natal), Decisao.fora);
    expect(p.decidir('3 years ago', natal), Decisao.fora);
    expect(p.decidir('2 weeks ago', natal), Decisao.fora);
  });

  test('data relativa que cruza a virada fica em dúvida', () {
    expect(const Periodo(2017).decidir('8 years ago', natal), Decisao.duvida);
    expect(
        const Periodo(2017, somente: true).decidir('9 years ago', natal),
        Decisao.duvida);
  });

  test('chance de um comentário ser da época', () {
    expect(const Periodo(2017).chance('há 9 anos', natal), 1);
    expect(const Periodo(2017).chance('há 8 anos', natal), lessThan(.1));
    expect(const Periodo(2017).chance('há 8 anos', natal), greaterThan(0));
    expect(const Periodo(2017, somente: true).chance('há 9 anos', natal),
        greaterThan(.9));
    expect(const Periodo(2017).chance('há 3 anos', natal), 0);
  });

  test('sem data fica em dúvida', () {
    expect(const Periodo(2017).decidir(null, natal), Decisao.duvida);
    expect(const Periodo(2017).decidir('ontem', natal), Decisao.duvida);
  });
}
