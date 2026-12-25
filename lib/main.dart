import 'package:audio_service/audio_service.dart';
import 'package:flutter/material.dart';
import 'package:logging/logging.dart';
import 'package:media_kit/media_kit.dart';

import 'dados/fonte_explode.dart';
import 'diagnostico.dart';
import 'player/tocador.dart';
import 'telas/tela_de_teste.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  MediaKit.ensureInitialized();
  Logger.root.level = Level.WARNING;
  Logger.root.onRecord.listen((r) => anotar('${r.loggerName}: ${r.message}'));

  final fonte = FonteExplode();
  final tocador = await AudioService.init(
    builder: () => Tocador(fonte),
    config: const AudioServiceConfig(
      androidNotificationChannelId: 'dev.jefferson.videos.tocando',
      androidNotificationChannelName: 'Tocando agora',
      // Mantém o serviço vivo na pausa. O Android 12+ pode barrar a volta.
      androidStopForegroundOnPause: false,
    ),
  );
  runApp(AnnoApp(fonte: fonte, tocador: tocador));
}

class AnnoApp extends StatelessWidget {
  const AnnoApp({super.key, required this.fonte, required this.tocador});

  final FonteExplode fonte;
  final Tocador tocador;

  @override
  Widget build(BuildContext context) => MaterialApp(
        title: 'Anno',
        debugShowCheckedModeBanner: false,
        theme: ThemeData(
          brightness: Brightness.dark,
          scaffoldBackgroundColor: Colors.black,
          colorScheme: const ColorScheme.dark(
            primary: Color(0xFFFF4A57),
            surface: Colors.black,
          ),
        ),
        home: TelaDeTeste(fonte: fonte, tocador: tocador),
      );
}
