import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../dados/fonte_de_videos.dart';

enum Modo { audio, video }

enum Repetir { nao, fila, uma }

/// O que as telas enxergam do player.
abstract interface class Reprodutor {
  ValueListenable<ItemVideo?> get atual;
  ValueListenable<List<ItemVideo>> get fila;
  ValueListenable<Modo> get modo;
  ValueListenable<bool> get tocando;
  ValueListenable<bool> get carregando;
  ValueListenable<Duration> get posicao;
  ValueListenable<Duration> get duracao;
  ValueListenable<String?> get erro;

  /// Verdadeiro quando o erro atual é de verificação de idade no YouTube.
  ValueListenable<bool> get restritoPorIdade;

  /// Verdadeiro quando o YouTube pediu verificação de bot nesta rede.
  ValueListenable<bool> get verificacaoDeBot;
  ValueListenable<Repetir> get repetir;
  ValueListenable<double> get velocidade;

  /// Alturas que este vídeo oferece, da menor para a maior.
  ValueListenable<List<int>> get qualidades;

  /// O que está na tela agora. `null` enquanto não há imagem.
  ValueListenable<int?> get qualidadeAtual;

  /// A escolhida pela pessoa. Zero é automática.
  ValueListenable<int> get qualidadeEscolhida;

  /// Hora em que o timer pausa. `null` quando está desligado.
  ValueListenable<DateTime?> get dormirEm;

  Future<void> tocar(ItemVideo item, List<ItemVideo> fila, {Modo? modo});

  /// Cancela o pulo automático e tenta achar outra versão pública da música.
  Future<bool> tentarOutraVersao();

  /// Põe no fim da fila o que ainda não está nela.
  void completarFila(List<ItemVideo> itens);

  /// Põe logo depois do que está tocando.
  void tocarASeguir(ItemVideo item);

  /// Troca tudo que ainda vai tocar. O atual e os que já foram ficam.
  void mudarProximos(List<ItemVideo> itens);

  /// Muda a ordem do que ainda vai tocar. Zero é o próximo.
  void moverNaFila(int de, int para);

  /// Embaralha o que ainda vai tocar.
  void embaralhar();
  void mudarRepeticao(Repetir r);
  Future<void> mudarVelocidade(double v);
  void dormir(Duration? daquiA);

  Future<void> mudarQualidade(int altura);
  Future<void> trocarModo(Modo novo);
  Future<void> play();
  Future<void> pause();
  Future<void> seek(Duration position);
  Future<void> skipToNext();
  Future<void> skipToPrevious();

  Widget imagem();
}

/// O que ainda vai tocar depois do atual.
List<ItemVideo> proximos(Reprodutor r) {
  final fila = r.fila.value;
  final i = fila.indexWhere((v) => v.id == r.atual.value?.id);
  return i < 0 ? const [] : fila.sublist(i + 1);
}

/// A fila com outros próximos. Sem nada tocando, fica como está.
List<ItemVideo> filaCom(Reprodutor r, List<ItemVideo> itens) {
  final fila = r.fila.value;
  final i = fila.indexWhere((v) => v.id == r.atual.value?.id);
  return i < 0 ? fila : [...fila.take(i + 1), ...itens];
}

/// A fila depois de mover um dos próximos.
List<ItemVideo> filaMovida(Reprodutor r, int de, int para) {
  final fila = [...r.fila.value];
  final antes = fila.length - proximos(r).length;
  final v = fila.removeAt(antes + de);
  return fila..insert(antes + para, v);
}

/// Melhor altura disponível para o que a pessoa pediu (zero: automática).
int? alturaPara(List<int> alturas, int pedida, {int teto = 720}) {
  if (alturas.isEmpty) return null;
  final limite = pedida == 0 ? teto : pedida;
  return alturas.where((a) => a <= limite).lastOrNull ?? alturas.first;
}
