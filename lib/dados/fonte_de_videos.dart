import 'filtro_ano.dart';

class ItemVideo {
  const ItemVideo({
    required this.id,
    required this.titulo,
    required this.canal,
    required this.capa,
    this.duracao,
    this.dataTexto,
  });

  final String id;
  final String titulo;
  final String canal;
  final Uri capa;
  final Duration? duracao;
  final String? dataTexto;
}

class Faixa {
  const Faixa(this.url, this.descricao);

  final Uri url;
  final String descricao;
}

/// Endereços para tocar um vídeo. Eles vencem, então não devem ser guardados.
class Faixas {
  const Faixas({required this.origem, this.audio, this.video, this.junto});

  /// Qual acesso ao YouTube funcionou. Aparece no diagnóstico.
  final String origem;
  final Faixa? audio;
  final Faixa? video;

  /// Vídeo e áudio no mesmo arquivo. Reserva, no máximo 360p.
  final Faixa? junto;
}

/// Única porta para o YouTube. Nenhuma tela conhece a biblioteca por trás.
abstract class FonteDeVideos {
  Future<List<ItemVideo>> buscar(String termo, Periodo periodo);
  Future<Faixas> faixas(String id);
  Future<DateTime?> dataExata(String id);
  void invalidarFaixas(String id) {}
  void fechar();
}
