import 'filtro_ano.dart';

class ItemVideo {
  const ItemVideo({
    required this.id,
    required this.titulo,
    required this.canal,
    required this.capa,
    this.duracao,
    this.dataTexto,
    this.canalId,
    this.musica = false,
    this.visualizacoes,
  });

  final String id;
  final String titulo;
  final String canal;
  final Uri capa;
  final Duration? duracao;
  final String? dataTexto;
  final String? canalId;

  /// Veio de uma área de música. Decide o modo Automático.
  final bool musica;
  final int? visualizacoes;

  ItemVideo comoMusica() => ItemVideo(
        id: id,
        titulo: titulo,
        canal: canal,
        capa: capa,
        duracao: duracao,
        dataTexto: dataTexto,
        canalId: canalId,
        musica: true,
        visualizacoes: visualizacoes,
      );

  /// Dentro do próprio canal, o YouTube não repete de quem é o vídeo.
  ItemVideo doCanal(String id, String nome) => ItemVideo(
        id: this.id,
        titulo: titulo,
        canal: canal.isEmpty ? nome : canal,
        capa: capa,
        duracao: duracao,
        dataTexto: dataTexto,
        canalId: canalId ?? id,
        musica: musica,
        visualizacoes: visualizacoes,
      );

  Map<String, Object?> paraJson() => {
        'id': id,
        'titulo': titulo,
        'canal': canal,
        'capa': '$capa',
        'segundos': duracao?.inSeconds,
        'canalId': canalId,
        'musica': musica,
        'vistas': visualizacoes,
      };

  /// A data relativa não é salva: "há 9 anos" envelhece errado.
  static ItemVideo deJson(Map<String, Object?> j) => ItemVideo(
        id: j['id']! as String,
        titulo: j['titulo']! as String,
        canal: j['canal']! as String,
        capa: Uri.parse(j['capa']! as String),
        duracao: j['segundos'] == null
            ? null
            : Duration(seconds: j['segundos']! as int),
        canalId: j['canalId'] as String?,
        musica: j['musica'] == true,
        visualizacoes: j['vistas'] as int?,
        // Só o que fica guardado poucos dias leva a data.
        dataTexto: j['data'] as String?,
      );
}

class Faixa {
  const Faixa(this.url, this.descricao, {this.altura = 0});

  final Uri url;
  final String descricao;
  final int altura;
}

/// Endereços para tocar um vídeo. Eles vencem, então não devem ser guardados.
class Faixas {
  const Faixas(
      {required this.origem,
      this.audio,
      this.video,
      this.junto,
      this.videos = const []});

  /// Qual acesso ao YouTube funcionou. Aparece no diagnóstico.
  final String origem;
  final Faixa? audio;
  final Faixa? video;

  /// Só imagem, da menor para a maior qualidade.
  final List<Faixa> videos;

  /// Vídeo e áudio no mesmo arquivo. Reserva, no máximo 360p.
  final Faixa? junto;
}

/// O YouTube exige conta para confirmar a idade neste vídeo.
class VideoRestritoPorIdade implements Exception {
  const VideoRestritoPorIdade(this.id);

  final String id;

  @override
  String toString() => 'Vídeo $id restrito por idade.';
}

/// Reconhece a recusa por idade, sem confundir com "confirm you're not a bot".
bool ehRestritoPorIdade(Object erro) =>
    erro is VideoRestritoPorIdade ||
    '$erro'.toLowerCase().contains('confirm your age');

/// O YouTube pediu verificação de bot nesta rede/IP.
class VerificacaoDeBot implements Exception {
  const VerificacaoDeBot();

  @override
  String toString() => 'O YouTube pediu verificação nesta rede.';
}

/// Reconhece o bloqueio de bot por IP, sem confundir com restrição por idade.
bool ehVerificacaoDeBot(Object erro) =>
    erro is VerificacaoDeBot || '$erro'.toLowerCase().contains('not a bot');

/// Única porta para o YouTube. Nenhuma tela conhece a biblioteca por trás.
abstract class FonteDeVideos {
  Future<List<ItemVideo>> buscar(String termo, Periodo periodo);
  Future<Faixas> faixas(String id);
  Future<DateTime?> dataExata(String id);
  void invalidarFaixas(String id) {}
  void fechar();
}
