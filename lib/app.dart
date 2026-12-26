import 'package:flutter/material.dart';

import 'estado/anno.dart';
import 'telas/casca.dart';
import 'tema/escala.dart';
import 'tema/tema.dart';

class AnnoApp extends StatelessWidget {
  const AnnoApp(this.anno, {super.key});

  final Anno anno;

  @override
  Widget build(BuildContext context) => AnnoEscopo(
        anno: anno,
        child: ListenableBuilder(
          listenable: anno.ajustes,
          builder: (context, _) => MaterialApp(
            title: 'Anno',
            debugShowCheckedModeBanner: false,
            theme: montarTema(Brightness.light),
            darkTheme: montarTema(Brightness.dark),
            themeMode: anno.ajustes.escuro ? ThemeMode.dark : ThemeMode.light,
            builder: (context, filho) => Escala(
                fator: anno.ajustes.tamanho.fator, child: filho!),
            home: const Casca(),
          ),
        ),
      );
}
