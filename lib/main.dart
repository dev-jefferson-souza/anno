import 'dart:async';

import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:logging/logging.dart';
import 'package:media_kit/media_kit.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'app.dart';
import 'dados/catalogo_guardado.dart';
import 'dados/catalogo_youtube.dart';
import 'dados/fonte_explode.dart';
import 'diagnostico.dart';
import 'estado/anno.dart';
import 'estado/guardado.dart';
import 'player/tocador.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  iniciarDiagnostico();
  anotarErros();
  MediaKit.ensureInitialized();
  await SystemChrome.setPreferredOrientations([DeviceOrientation.portraitUp]);
  await SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  Logger.root.level = Level.WARNING;
  Logger.root.onRecord.listen((r) => anotar('${r.loggerName}: ${r.message}'));

  final guardado = await SharedPreferences.getInstance();
  final biblioteca = Biblioteca(guardado);
  final tocador = await AudioService.init(
    builder: () => Tocador(FonteExplode()),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'dev.jefferson.videos.tocando',
      androidNotificationChannelName: 'Tocando agora',
      androidNotificationIcon: 'drawable/ic_notificacao',
      // Mantém o serviço vivo na pausa. O Android 12+ pode barrar a volta.
      androidStopForegroundOnPause: false,
    ),
  );
  final catalogo = CatalogoYoutube();
  final ajustes = Ajustes(guardado);
  final anno = Anno(
    ajustes: ajustes,
    biblioteca: biblioteca,
    catalogo: catalogo,
    catalogoDoRecomendador: CatalogoGuardado(catalogo, guardado),
    reprodutor: tocador,
  );
  tocador
    ..aoTocar = biblioteca.registrar
    ..aoRestringirPorIdade = biblioteca.marcarRestritoPorIdade
    ..buscarOutraVersao = (item, ignorar) {
      return anno.recomendador.outraVersao(
        item,
        ajustes.periodo,
        ignorar: ignorar,
      );
    }
    ..qualidadeEscolhida.value = ajustes.qualidade
    ..pularSemMusica = ajustes.pularSemMusica;
  ajustes.addListener(() => tocador.pularSemMusica = ajustes.pularSemMusica);

  runApp(AnnoApp(anno));
  // Depois da primeira tela, para não atrasar a abertura.
  WidgetsBinding.instance.addPostFrameCallback((_) => unawaited(lerQuedas()));
}
