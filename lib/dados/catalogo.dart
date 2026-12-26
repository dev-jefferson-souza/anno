import 'filtro_ano.dart';
import 'fonte_de_videos.dart';

enum Ordem {
  relevancia('Relevância'),
  maisVistos('Mais vistos'),
  curtos('Curtos'),
  longos('Longos');

  const Ordem(this.nome);
  final String nome;
}

class Pagina<T> {
  const Pagina(this.itens, [this.proxima, this.continuacao]);

  final List<T> itens;
  final Future<Pagina<T>> Function()? proxima;

  /// Token de continuação do YouTube, para seguir para a próxima página sem
  /// precisar refazer a anterior.
  final String? continuacao;
}

class Comentario {
  const Comentario(
    this.autor,
    this.texto,
    this.quando, {
    this.incerto = false,
    this.curtidas = '',
    this.foto,
    this.doCanal = false,
    this.tokenDasRespostas,
    this.respostas,
  });

  final String autor;
  final String texto;
  final String quando;

  /// Pode ser do comecinho do ano seguinte.
  final bool incerto;

  /// Como o YouTube escreve, "852 mil". É o número de hoje.
  final String curtidas;
  final Uri? foto;

  /// Escrito por quem publicou o vídeo.
  final bool doCanal;

  /// Onde buscar as respostas, se houver.
  final String? tokenDasRespostas;

  /// Busca as respostas do período. `null` se ninguém respondeu.
  final Future<Pagina<Comentario>> Function()? respostas;

  Comentario comData(String quando,
          {required bool incerto,
          Future<Pagina<Comentario>> Function()? respostas}) =>
      Comentario(autor, texto, quando,
          incerto: incerto,
          curtidas: curtidas,
          foto: foto,
          doCanal: doCanal,
          tokenDasRespostas: tokenDasRespostas,
          respostas: respostas);
}

/// Tudo que não é tocar: busca, sugestões, relacionados, canal e comentários.
abstract interface class Catalogo {
  Future<Pagina<ItemVideo>> buscar(String termo, Periodo periodo,
      {Ordem ordem = Ordem.relevancia});

  /// Continua uma busca a partir de um token salvo, sem refazer a página 1.
  /// Retorna `null` se a fonte não suportar continuação direta.
  Future<Pagina<ItemVideo>>? continuarBusca(
          String continuacao, Periodo periodo) =>
      null;

  Future<List<String>> sugestoes(String inicio);
  Future<List<ItemVideo>> relacionados(ItemVideo item, Periodo periodo);
  Future<Pagina<ItemVideo>> canal(String id, String nome, Periodo periodo);

  /// Quem publicou, quando o item não sabe.
  Future<({String id, String nome})?> donoDe(ItemVideo item);

  /// País que o canal declara, como "Brasil". Vazio se ele não diz.
  Future<String> paisDoCanal(String canalId);
  Future<Pagina<Comentario>> comentarios(ItemVideo item, Periodo periodo);
}
