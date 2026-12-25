import 'package:flutter/foundation.dart';

/// Registro curto que o dono do app consegue copiar e mandar.
final linhasDeDiagnostico = ValueNotifier<List<String>>(const []);

void anotar(String texto) {
  final h = DateTime.now().toIso8601String().substring(11, 19);
  final linha = '$h  $texto';
  debugPrint(linha);
  final antes = linhasDeDiagnostico.value;
  linhasDeDiagnostico.value = [
    ...antes.length >= 200 ? antes.skip(antes.length - 199) : antes,
    linha,
  ];
}
