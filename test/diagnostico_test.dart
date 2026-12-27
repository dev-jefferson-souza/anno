import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:videos/diagnostico.dart';

void main() {
  final avisos =
      TestWidgetsFlutterBinding.ensureInitialized().defaultBinaryMessenger;

  test('a última linha antes da queda aparece na abertura seguinte', () {
    final pasta = Directory.systemTemp.createTempSync('anno');
    addTearDown(() => pasta.deleteSync(recursive: true));
    iniciarDiagnostico(pasta: pasta);
    for (var i = 0; i < 100; i++) {
      anotar('linha $i');
    }
    // Sem fechar nada, como numa queda.
    iniciarDiagnostico(pasta: pasta);
    linhasDeDiagnostico.value = const [];
    anotar('abriu de novo');

    final [antes, agora] = textoDoDiagnostico().split('== Esta sessão');
    expect(antes, contains('== Sessão anterior'));
    expect(antes, contains('linha 99'));
    expect(antes, isNot(contains('linha 10\n')), reason: 'só o final');
    expect(agora, contains('abriu de novo'));
    expect(agora, isNot(contains('linha 99')));
  });

  test('mostra o motivo que o Android guardou', () async {
    const canal = MethodChannel('anno/diagnostico');
    avisos.setMockMethodCallHandler(
        canal, (_) async => ['26/12 22:58:01  faltou memória']);
    addTearDown(() => avisos.setMockMethodCallHandler(canal, null));
    await lerQuedas();
    expect(textoDoDiagnostico(),
        startsWith('== Fechou sozinho\n26/12 22:58:01  faltou memória'));
  });
}
