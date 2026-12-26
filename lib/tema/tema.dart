import 'package:flutter/material.dart';

/// Todas as cores do app. Mudou aqui, mudou em todo lugar.
class Cores {
  const Cores({
    required this.fundo,
    required this.texto,
    required this.textoSuave,
    required this.badge,
    required this.elevada,
    required this.trilho,
    required this.acao,
    required this.destaque,
    required this.sombra,
    required this.brilho,
    required this.brilhoDaBorda,
    required this.luzAmbiente,
  });

  final Color fundo;
  final Color texto;
  final Color textoSuave;
  final Color badge;
  final Color elevada;
  final Color trilho;

  /// Vermelho de botão cheio, com branco por cima.
  final Color acao;

  /// Vermelho para ícone e texto sobre o fundo.
  final Color destaque;
  final Color sombra;

  /// No claro a sombra se inverte: a peça recebe luz por cima e só um toque
  /// azulado embaixo. No escuro não existe.
  final Color brilho;
  final Color brilhoDaBorda;

  /// Força da capa desfocada atrás do player.
  final double luzAmbiente;

  /// Detalhe por cima da cor da capa, onde o texto suave some.
  Color get textoDoFlutuante => texto.withValues(alpha: .78);

  static const escuro = Cores(
    fundo: Color(0xFF000000),
    texto: Color(0xFFF7F7F8),
    textoSuave: Color(0xFFA5A5AB),
    badge: Color(0xFF2A2A2E),
    elevada: Color(0xFF1A1A1D),
    trilho: Color(0x33FFFFFF),
    acao: Color(0xFFE3142A),
    destaque: Color(0xFFFF4A57),
    sombra: Color(0x99000000),
    brilho: Color(0x00FFFFFF),
    brilhoDaBorda: Color(0x17FFFFFF),
    luzAmbiente: .6,
  );

  static const claro = Cores(
    fundo: Color(0xFFEEF0F4),
    texto: Color(0xFF14161C),
    textoSuave: Color(0xFF565B68),
    badge: Color(0xFFDFE3EA),
    elevada: Color(0xFFFFFFFF),
    trilho: Color(0x2414161C),
    acao: Color(0xFFD90F25),
    destaque: Color(0xFFC30C20),
    sombra: Color(0x33667089),
    brilho: Color(0xF2FFFFFF),
    brilhoDaBorda: Color(0xB3FFFFFF),
    luzAmbiente: .5,
  );

  static Cores de(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark ? escuro : claro;
}

/// Espaços e cantos. O tamanho geral é ajustado em [Escala].
abstract final class Medidas {
  static const margem = 20.0;
  static const vao = 14.0;
  static const cantoGrande = 28.0;
  static const canto = 22.0;
  static const cantoMenor = 18.0;
  static const cantoFolha = 34.0;
  static const toque = 44.0;

  /// Espaço no fim das listas para nada ficar atrás do dock.
  static const reservaDoDock = 190.0;
}

abstract final class Movimento {
  static const entrada = Duration(milliseconds: 460);
  static const saida = Duration(milliseconds: 180);
  static const passo = Duration(milliseconds: 50);
  static const passosMaximos = 6;
  static const sobe = 20.0;
  static const desce = 10.0;
  static const curva = Cubic(.2, .8, .2, 1);
  static const mola = Cubic(.3, 1.6, .5, 1);
}

abstract final class Letras {
  static const titulo = TextStyle(
      fontSize: 30, fontWeight: FontWeight.w700, letterSpacing: -1, height: 1);
  static const secao = TextStyle(
      fontSize: 20,
      fontWeight: FontWeight.w700,
      letterSpacing: -.4,
      height: 1.2);
  static const folha = TextStyle(
      fontSize: 22,
      fontWeight: FontWeight.w700,
      letterSpacing: -.5,
      height: 1.2);
  static const item =
      TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.28);
  static const botao =
      TextStyle(fontSize: 15, fontWeight: FontWeight.w600, height: 1.2);
  static const detalhe = TextStyle(fontSize: 14, height: 1.3);
}

ThemeData montarTema(Brightness brilho) {
  final c = brilho == Brightness.dark ? Cores.escuro : Cores.claro;
  final base = ThemeData(
    brightness: brilho,
    fontFamily: 'Onest',
    scaffoldBackgroundColor: c.fundo,
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    colorScheme: ColorScheme.fromSeed(
      seedColor: c.acao,
      brightness: brilho,
      primary: c.destaque,
      surface: c.fundo,
      onSurface: c.texto,
    ),
  );
  return base.copyWith(
    textTheme: base.textTheme.apply(bodyColor: c.texto, displayColor: c.texto),
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: c.destaque,
      selectionHandleColor: c.destaque,
      selectionColor: c.destaque.withValues(alpha: .3),
    ),
    sliderTheme: SliderThemeData(
      trackHeight: 7,
      activeTrackColor: c.acao,
      inactiveTrackColor: c.trilho,
      thumbColor: Colors.white,
      overlayShape: SliderComponentShape.noOverlay,
      thumbShape:
          const RoundSliderThumbShape(enabledThumbRadius: 10, elevation: 4),
      trackShape: const RoundedRectSliderTrackShape(),
    ),
  );
}
