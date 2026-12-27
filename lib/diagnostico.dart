import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Registro curto que o dono do app consegue copiar e mandar.
final linhasDeDiagnostico = ValueNotifier<List<String>>(const []);

/// O mesmo registro em arquivo. Se o app cair, a próxima abertura ainda lê.
RandomAccessFile? _arquivo;
List<String> _anterior = const [];
List<String> _quedas = const [];

void anotar(String texto) {
  final h = DateTime.now().toIso8601String().substring(11, 19);
  final linha = '$h  $texto';
  debugPrint(linha);
  final antes = linhasDeDiagnostico.value;
  linhasDeDiagnostico.value = [
    ...antes.length >= 200 ? antes.skip(antes.length - 199) : antes,
    linha,
  ];
  try {
    // Na hora, e não depois: o que importa é a última linha antes da queda.
    _arquivo?.writeStringSync('$linha\n');
  } on FileSystemException {
    _arquivo = null;
  }
}

/// Guarda o registro da sessão anterior e começa outro.
void iniciarDiagnostico({Directory? pasta}) {
  try {
    final f = File('${(pasta ?? Directory.systemTemp).path}/anno_registro.txt');
    if (f.existsSync()) {
      final linhas = f.readAsLinesSync();
      _anterior = linhas.sublist(max(0, linhas.length - 60));
    }
    _arquivo = f.openSync(mode: FileMode.write);
    final hoje = DateTime.now().toIso8601String().substring(0, 10);
    _arquivo!.writeStringSync('Aberto em $hoje\n');
  } on FileSystemException catch (e) {
    anotar('Registro em arquivo não abriu: $e');
  }
}

/// Erros do Flutter não derrubam o app, mas antes sumiam sem deixar rastro.
void anotarErros() {
  final antes = FlutterError.onError;
  FlutterError.onError = (d) {
    anotar('ERRO na tela: ${d.exceptionAsString()}\n${_comeco(d.stack)}');
    antes?.call(d);
  };
  PlatformDispatcher.instance.onError = (e, s) {
    anotar('ERRO sem dono: $e\n${_comeco(s)}');
    return true;
  };
}

String _comeco(StackTrace? s) => '$s'.split('\n').take(8).join('\n');

/// Pergunta ao Android por que o app fechou sozinho nos últimos dias.
Future<void> lerQuedas() async {
  try {
    _quedas = await const MethodChannel('anno/diagnostico')
            .invokeListMethod<String>('quedas') ??
        const [];
  } on MissingPluginException {
    // iPhone e testes não têm esta parte.
  } on PlatformException catch (e) {
    anotar('Fechamentos não lidos: $e');
  }
}

/// Tudo que vai para a área de transferência.
String textoDoDiagnostico() => [
      if (_quedas.isNotEmpty) ...['== Fechou sozinho', ..._quedas, ''],
      if (_anterior.isNotEmpty) ...['== Sessão anterior', ..._anterior, ''],
      '== Esta sessão',
      ...linhasDeDiagnostico.value,
    ].join('\n');
