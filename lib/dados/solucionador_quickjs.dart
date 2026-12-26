import 'dart:async';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:http/http.dart' as http;
import 'package:quickjs_engine/quickjs_engine.dart';
import 'package:youtube_explode_dart/js_challenge.dart';

import '../diagnostico.dart';

/// Resolve desafios JavaScript do YouTube (assinatura e parâmetro `n`) usando
/// QuickJS-NG embutido em um isolate próprio, sem travar a interface.
class SolucionadorQuickJs extends BaseEJSSolver {
  SolucionadorQuickJs({Future<String> Function()? carregarModulos})
      : _carregarModulos = carregarModulos ?? _baixarModulosEjs;

  final Future<String> Function() _carregarModulos;

  static const _pilhaBytes = 8 * 1024 * 1024;
  static const _memoriaBytes = 256 * 1024 * 1024;

  // Módulos oficiais yt-dlp/ejs 0.9.0 (com suporte aos players atuais do YouTube).
  static const _libUrl =
      'https://github.com/yt-dlp/ejs/releases/download/0.9.0/yt.solver.lib.min.js';
  static const _libHash =
      'e6fe4b2737342acc9d89fa5f92d396327f70e4eb440502559dd10698db4eeb92';
  static const _coreUrl =
      'https://github.com/yt-dlp/ejs/releases/download/0.9.0/yt.solver.core.min.js';
  static const _coreHash =
      '0d53402acfb7633a0cef0f7721a4c6afcaf535e69b9929b3735cd91d86b4d304';

  static String? _modulosEmCache;

  static Future<String> _baixarModulosEjs() async {
    if (_modulosEmCache != null) return _modulosEmCache!;

    final respostas = await Future.wait([
      http.get(Uri.parse(_libUrl)),
      http.get(Uri.parse(_coreUrl)),
    ]);
    final libResp = respostas[0];
    final coreResp = respostas[1];

    if (libResp.statusCode != 200 || coreResp.statusCode != 200) {
      throw Exception(
        'Falha ao baixar módulos EJS (${libResp.statusCode}/${coreResp.statusCode}).',
      );
    }
    if (sha256.convert(libResp.bodyBytes).toString() != _libHash) {
      throw Exception('Hash inválido em yt.solver.lib.min.js.');
    }
    if (sha256.convert(coreResp.bodyBytes).toString() != _coreHash) {
      throw Exception('Hash inválido em yt.solver.core.min.js.');
    }

    return _modulosEmCache = '''
${libResp.body}
function require(name) {
  const result = (lib?.lib ?? lib)[name];
  if (!result) {
    throw new Error("Missing library: " + name);
  }
  return result;
}
if (typeof structuredClone !== "function") {
  globalThis.structuredClone = function(x) { return JSON.parse(JSON.stringify(x)); };
}
${coreResp.body}
if (typeof jsc !== "function" && jsc && typeof jsc.default === "function") {
  globalThis.jsc = jsc.default;
}
''';
  }

  Isolate? _isolate;
  SendPort? _envio;
  ReceivePort? _recebimento;
  Future<SendPort>? _iniciando;
  bool _fechado = false;
  int _proximoId = 0;
  final _pendentes = <int, Completer<String>>{};

  Future<SendPort> _garantirIsolate() {
    if (_fechado) {
      return Future.error(StateError('Solucionador QuickJS já foi fechado.'));
    }
    if (_envio != null) return Future.value(_envio!);
    return _iniciando ??= _iniciar().catchError((Object e, StackTrace s) {
      _iniciando = null;
      Error.throwWithStackTrace(e, s);
    });
  }

  Future<SendPort> _iniciar() async {
    final relogio = Stopwatch()..start();
    final modulos = await _carregarModulos();
    if (_fechado) {
      throw StateError('Solucionador QuickJS fechado durante a inicialização.');
    }

    final porta = ReceivePort();
    final pronto = Completer<SendPort>();
    final isolate = await Isolate.spawn(_executarIsolate, porta.sendPort);

    porta.listen(
      (msg) {
        if (msg is SendPort) {
          if (!pronto.isCompleted) pronto.complete(msg);
          return;
        }
        if (msg is List && msg.length == 3) {
          final id = msg[0] as int;
          final resultado = msg[1] as String?;
          final erro = msg[2] as String?;
          final completer = _pendentes.remove(id);
          if (completer == null || completer.isCompleted) return;
          if (erro != null) {
            completer.completeError(Exception('QuickJS: $erro'));
          } else {
            completer.complete(resultado ?? '');
          }
        }
      },
      onDone: () {
        _falharPendentes('Isolate QuickJS encerrado.');
      },
    );

    final envio = await pronto.future;
    try {
      await _avaliarNoIsolate(envio, modulos, nome: 'ejs_modules.js');
    } catch (_) {
      envio.send(null);
      porta.close();
      isolate.kill(priority: Isolate.beforeNextEvent);
      rethrow;
    }

    if (_fechado) {
      envio.send(null);
      porta.close();
      isolate.kill(priority: Isolate.beforeNextEvent);
      throw StateError('Solucionador QuickJS fechado durante a inicialização.');
    }

    _isolate = isolate;
    _recebimento = porta;
    _envio = envio;
    anotar('QuickJS pronto em ${relogio.elapsedMilliseconds} ms');
    return envio;
  }

  Future<String> _avaliarNoIsolate(
    SendPort envio,
    String codigo, {
    String? nome,
  }) {
    final id = ++_proximoId;
    final completer = Completer<String>();
    _pendentes[id] = completer;
    envio.send(<Object?>[id, codigo, nome]);
    return completer.future;
  }

  @override
  Future<String> executeJavaScript(String jsCode) async {
    final envio = await _garantirIsolate();
    return _avaliarNoIsolate(envio, jsCode, nome: 'ejs_call.js');
  }

  void _falharPendentes(String motivo) {
    final pendentes = _pendentes.values.toList();
    _pendentes.clear();
    for (final c in pendentes) {
      if (!c.isCompleted) c.completeError(StateError(motivo));
    }
  }

  @override
  void dispose() {
    if (_fechado) return;
    _fechado = true;
    _envio?.send(null);
    _envio = null;
    _recebimento?.close();
    _recebimento = null;
    _isolate?.kill(priority: Isolate.beforeNextEvent);
    _isolate = null;
    _falharPendentes('Solucionador QuickJS fechado.');
  }

  static void _executarIsolate(SendPort resposta) {
    final entrada = ReceivePort();
    resposta.send(entrada.sendPort);

    final runtime = QuickJsRuntime2(
      stackSize: _pilhaBytes,
      memoryLimit: _memoriaBytes,
    );

    entrada.listen((msg) {
      if (msg == null) {
        runtime.dispose();
        entrada.close();
        return;
      }
      if (msg is! List || msg.length != 3) return;
      final id = msg[0] as int;
      final codigo = msg[1] as String;
      final nome = msg[2] as String?;
      try {
        final r = runtime.evaluate(
          nome == 'ejs_call.js'
              ? '(() => { try { return ($codigo); } catch (e) { throw e instanceof Error ? e : new Error(String(e)); } })()'
              : codigo,
          name: nome ?? '<eval>',
        );
        if (r.isError) {
          resposta.send(<Object?>[id, null, r.stringResult]);
        } else {
          resposta.send(<Object?>[id, r.stringResult, null]);
        }
      } catch (e) {
        resposta.send(<Object?>[id, null, '$e']);
      }
    });
  }
}
