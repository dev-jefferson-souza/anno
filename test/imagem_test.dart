import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:videos/dados/fonte_de_videos.dart';
import 'package:videos/player/energia.dart';
import 'package:videos/player/imagem.dart';

/// Um som que anda com o relógio do teste.
class _Som implements Mestre {
  _Som(this.t) : _zero = t.binding.clock.now();

  final WidgetTester t;
  final DateTime _zero;

  @override
  bool tocando = true;
  @override
  double velocidade = 1;
  @override
  Future<Duration> onde() async => t.binding.clock.now().difference(_zero);
}

class _Falsa implements Camada {
  _Falsa(this.t, this.demora, {this.quebra = false});

  final WidgetTester t;
  final Duration demora;
  final bool quebra;
  final feitos = <String>[];
  bool solta = false;
  bool toca = false;
  Duration _base = Duration.zero;
  DateTime? _desde;

  @override
  bool esperando = false;

  @override
  Future<void> preparar(Faixa f, Duration onde, {bool pressa = false}) async {
    feitos.add('abrir ${f.altura}');
    _base = onde;
    await Future<void>.delayed(demora);
    if (quebra) throw StateError('sem rede');
  }

  @override
  Future<void> play() async {
    _desde = t.binding.clock.now();
    toca = true;
  }

  @override
  Future<void> pause() async {
    _base = await posicao();
    _desde = null;
    toca = false;
  }

  @override
  Future<void> seek(Duration onde) async {
    feitos.add('pular');
    _base = onde;
    if (toca) _desde = t.binding.clock.now();
  }

  @override
  Future<void> velocidade(double v) async => feitos.add('v$v');

  @override
  Future<Duration> posicao() async =>
      _base +
      (_desde == null
          ? Duration.zero
          : t.binding.clock.now().difference(_desde!));

  @override
  Widget tela() => const SizedBox();
  @override
  Future<void> soltar() async => solta = true;
}

Faixa _f(int altura) =>
    Faixa(Uri.parse('https://x.test/$altura'), '$altura', altura: altura);

void main() {
  test('correção: nada, ajuste leve ou pulo', () {
    expect(corrigir(const Duration(milliseconds: 20)), isA<Nada>());
    final frente = corrigir(const Duration(milliseconds: 200)) as Ajustar;
    expect(frente.fator, lessThan(1));
    final atras = corrigir(const Duration(milliseconds: -200)) as Ajustar;
    expect(atras.fator, greaterThan(1));
    expect(corrigir(const Duration(seconds: 2)), isA<Pular>());
  });

  testWidgets('a antiga segue passando até a nova estar pronta', (t) async {
    final baixa = _Falsa(t, const Duration(milliseconds: 300));
    final boa = _Falsa(t, const Duration(seconds: 6));
    final fila = [baixa, boa];
    final i = Imagem(_Som(t), () => fila.removeAt(0));

    unawaited(i.mostrar(_f(144)));
    await t.pump(const Duration(milliseconds: 310));
    await t.pump(const Duration(seconds: 2));
    expect(i.altura.value, 144);
    expect(baixa.toca, isTrue);

    unawaited(i.mostrar(_f(720)));
    // Durante todo o carregamento a baixa continua na tela e tocando.
    for (var s = 0; s < 5; s++) {
      await t.pump(const Duration(seconds: 1));
      expect(i.altura.value, 144);
      expect(i.camadas.value, [baixa]);
      expect(baixa.toca, isTrue);
      expect(baixa.solta, isFalse);
    }
    await t.pump(const Duration(milliseconds: 1100));
    await t.pump(const Duration(milliseconds: 130));
    await t.pump(const Duration(milliseconds: 600));
    expect(i.altura.value, 720);
    expect(boa.toca, isTrue);
    // A nova entra a tempo com o som.
    final som = await i.som();
    final diferenca = await boa.posicao() - som;
    expect(diferenca.inMilliseconds.abs(), lessThan(120));

    await t.pump(const Duration(seconds: 1));
    await t.pump(const Duration(seconds: 1));
    expect(baixa.solta, isTrue);
    expect(i.camadas.value, [boa]);
    unawaited(i.desligar());
    await t.pump(const Duration(seconds: 1));
    expect(boa.solta, isTrue);
  });

  testWidgets('desistir no meio solta a que estava carregando', (t) async {
    final uma = _Falsa(t, const Duration(seconds: 3));
    final i = Imagem(_Som(t), () => uma);
    unawaited(i.mostrar(_f(720)));
    await t.pump(const Duration(seconds: 1));
    unawaited(i.desligar());
    await t.pump(const Duration(seconds: 3));
    expect(uma.solta, isTrue);
    expect(i.altura.value, isNull);
    expect(i.camadas.value, isEmpty);
  });

  testWidgets('se a melhor falha, a atual continua', (t) async {
    final baixa = _Falsa(t, Duration.zero);
    final ruim = _Falsa(t, const Duration(seconds: 1), quebra: true);
    final fila = [baixa, ruim];
    final i = Imagem(_Som(t), () => fila.removeAt(0));
    unawaited(i.mostrar(_f(144)));
    await t.pump(const Duration(milliseconds: 10));
    await t.pump(const Duration(seconds: 2));
    Object? erro;
    unawaited(i.mostrar(_f(720)).catchError((Object e) {
      erro = e;
      return false;
    }));
    await t.pump(const Duration(seconds: 2));
    expect(erro, isNotNull);
    expect(ruim.solta, isTrue);
    expect(i.altura.value, 144);
    expect(baixa.toca, isTrue);
    unawaited(i.desligar());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('avisa quando a internet não acompanha', (t) async {
    final uma = _Falsa(t, Duration.zero);
    var avisos = 0;
    final i = Imagem(_Som(t), () => uma)..aoEngasgar = () => avisos++;
    unawaited(i.mostrar(_f(720)));
    await t.pump(const Duration(milliseconds: 10));
    await t.pump(const Duration(seconds: 2));
    uma.esperando = true;
    await t.pump(const Duration(seconds: 2));
    expect(avisos, 1);
    unawaited(i.desligar());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('na pausa o relógio para, e volta com o som', (t) async {
    final uma = _Falsa(t, Duration.zero);
    final som = _Som(t);
    final i = Imagem(som, () => uma);
    unawaited(i.mostrar(_f(720)));
    await t.pump(const Duration(milliseconds: 10));
    await t.pump(const Duration(seconds: 2));
    som.tocando = false;
    unawaited(i.mestreMudou());
    await t.pump(const Duration(milliseconds: 10));
    expect(uma.toca, isFalse);
    expect(i.acertando, isFalse);
    som.tocando = true;
    unawaited(i.mestreMudou());
    await t.pump(const Duration(milliseconds: 10));
    expect(uma.toca, isTrue);
    expect(i.acertando, isTrue);
    unawaited(i.desligar());
    await t.pump(const Duration(seconds: 1));
    expect(i.acertando, isFalse);
  });

  test('a qualidade de entrada guarda menos adiantado', () {
    expect(reserva(144), lessThan(reserva(360)));
    expect(reserva(360), lessThan(reserva(720)));
    expect(reserva(null), reserva(1080));
  });

  test('o sistema só é avisado quando erraria a posição', () {
    var agora = DateTime(2026);
    final p = PosicaoAvisada(agora: () => agora);
    expect(p.erraria(Duration.zero), isTrue);
    p.avisou(const Duration(seconds: 10), tocando: true, ritmo: 1);
    agora = agora.add(const Duration(minutes: 2));
    expect(p.erraria(const Duration(seconds: 130)), isFalse);
    expect(p.erraria(const Duration(seconds: 90)), isTrue, reason: 'pulo');
    p.avisou(const Duration(seconds: 90), tocando: true, ritmo: 2);
    agora = agora.add(const Duration(seconds: 10));
    expect(p.erraria(const Duration(seconds: 110)), isFalse);
    p.avisou(const Duration(seconds: 110), tocando: false, ritmo: 1);
    agora = agora.add(const Duration(hours: 1));
    expect(p.erraria(const Duration(seconds: 110)), isFalse);
  });

  testWidgets('entra direto na qualidade certa, sem passar pela menor',
      (t) async {
    final uma = _Falsa(t, const Duration(seconds: 1));
    var criadas = 0;
    final i = Imagem(_Som(t), () {
      criadas++;
      return uma;
    });
    Faixa? entrou;
    unawaited(i.entrar(_f(720), reserva: _f(144)).then((f) => entrou = f));
    await t.pump(const Duration(milliseconds: 1010));
    await t.pump(const Duration(seconds: 2));
    expect(entrou?.altura, 720);
    expect(i.altura.value, 720);
    expect(criadas, 1);
    unawaited(i.desligar());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('se a certa falha, a menor entra no lugar', (t) async {
    final ruim = _Falsa(t, const Duration(seconds: 1), quebra: true);
    final baixa = _Falsa(t, Duration.zero);
    final fila = [ruim, baixa];
    final i = Imagem(_Som(t), () => fila.removeAt(0));
    Faixa? entrou;
    unawaited(i.entrar(_f(720), reserva: _f(144)).then((f) => entrou = f));
    await t.pump(const Duration(milliseconds: 1010));
    await t.pump(const Duration(milliseconds: 10));
    await t.pump(const Duration(seconds: 2));
    expect(entrou?.altura, 144);
    expect(ruim.solta, isTrue);
    unawaited(i.desligar());
    await t.pump(const Duration(seconds: 1));
  });

  testWidgets('desligar durante a falha não acende a menor', (t) async {
    final ruim = _Falsa(t, const Duration(seconds: 1), quebra: true);
    final fila = [ruim];
    final i = Imagem(_Som(t), () => fila.removeAt(0));
    unawaited(i.entrar(_f(720), reserva: _f(144)));
    await t.pump(const Duration(milliseconds: 500));
    unawaited(i.desligar());
    await t.pump(const Duration(seconds: 2));
    expect(i.camadas.value, isEmpty);
    expect(ruim.solta, isTrue);
  });
}
