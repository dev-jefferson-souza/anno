/// Uma categoria do Início: nome e o que buscar. `{ano}` vira o ano escolhido.
class Categoria {
  const Categoria(this.id, this.nome, this.termos, {this.propria = false});

  final String id;
  final String nome;
  final List<String> termos;
  final bool propria;

  bool get ehMusica => id == 'musica';

  String termoPara(int ano, int sorteio) =>
      termos[sorteio % termos.length].replaceAll('{ano}', '$ano');

  Map<String, Object?> paraJson() =>
      {'id': id, 'nome': nome, 'termo': termos.first};

  static Categoria deJson(Map<String, Object?> j) => Categoria(
      j['id']! as String, j['nome']! as String, [j['termo']! as String],
      propria: true);
}

const categoriasPadrao = <Categoria>[
  Categoria('musica', 'Música', [
    'clipe oficial {ano}',
    'official music video {ano}',
    'músicas mais tocadas {ano}',
    'rap official video {ano}',
  ]),
  Categoria('games', 'Games', [
    'gameplay português {ano}',
    'joguei pela primeira vez gameplay',
    'melhores jogos de videogame {ano}',
  ]),
  Categoria(
      'humor', 'Humor', ['humor {ano}', 'comédia vídeos engraçados {ano}']),
  Categoria('vlogs', 'Vlogs', ['vlog {ano}', 'minha rotina vlog {ano}']),
  Categoria(
      'filmes', 'Filmes e séries', ['trailer {ano}', 'cenas de séries {ano}']),
  Categoria('animacao', 'Animação', ['animação curta', 'animated short film']),
  Categoria('esportes', 'Esportes',
      ['melhores gols {ano}', 'esportes melhores momentos {ano}']),
  Categoria(
      'tecnologia', 'Tecnologia', ['review celular {ano}', 'tecnologia {ano}']),
  Categoria(
      'ciencia', 'Ciência', ['ciência curiosidades', 'como funciona ciência']),
  Categoria('documentarios', 'Documentários',
      ['documentário completo', 'documentário']),
  Categoria('culinaria', 'Culinária', ['receita fácil', 'receita como fazer']),
  Categoria('viagem', 'Viagem', ['viagem {ano}', 'mochilão viagem']),
  Categoria('carros', 'Carros', ['carros {ano}', 'restauração carro antigo']),
  Categoria(
      'faca', 'Faça você mesmo', ['faça você mesmo', 'diy como fazer em casa']),
  Categoria('aulas', 'Aulas', ['aula completa', 'como aprender aula']),
];

/// As nove primeiras vêm ligadas.
final categoriasIniciais = [for (final c in categoriasPadrao.take(9)) c.id];
