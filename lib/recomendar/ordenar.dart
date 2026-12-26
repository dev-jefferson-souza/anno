import 'dart:math';

import '../dados/filtro_ano.dart';
import '../dados/fonte_de_videos.dart';

const _acentos = {
  'á': 'a', 'à': 'a', 'â': 'a', 'ã': 'a', 'ä': 'a', 'å': 'a', //
  'é': 'e', 'è': 'e', 'ê': 'e', 'ë': 'e', //
  'í': 'i', 'ì': 'i', 'î': 'i', 'ï': 'i', //
  'ó': 'o', 'ò': 'o', 'ô': 'o', 'õ': 'o', 'ö': 'o', //
  'ú': 'u', 'ù': 'u', 'û': 'u', 'ü': 'u', 'ç': 'c', 'ñ': 'n', r'$': 's',
};

/// Minúsculas, sem acento e sem pontuação.
String simples(String s) => s
    .toLowerCase()
    .split('')
    .map((c) => _acentos[c] ?? c)
    .join()
    .replaceAll(RegExp(r"['’.]"), '')
    .replaceAll(RegExp('[^a-z0-9]+'), ' ')
    .trim();

/// O vídeo é mesmo de quem foi buscado? Olha título e canal.
bool fala(ItemVideo v, String nome) {
  final n = simples(nome);
  if (n.isEmpty) return false;
  if (' ${simples(v.titulo)} ${simples(v.canal)} '.contains(' $n ')) {
    return true;
  }
  // Canais costumam juntar tudo: "LilPumpVEVO".
  final junto = n.replaceAll(' ', '');
  return junto.length > 5 &&
      simples(v.canal).replaceAll(' ', '').startsWith(junto);
}

final _naoEhFaixa = RegExp(
    r'\b(type beat|mix|mixtape|playlist|compilation|full album|album completo|'
    r'nightcore|slowed|reverb|8d|karaoke|instrumental|cover|reaction|reacting|'
    r'react|reagindo|hour|hours|hora|horas|bass boosted|remake|tutorial|'
    r'interview|entrevista|news|ranking|top \d+|as melhores|mais tocadas)\b');

/// Faixa de verdade: nem coletânea, nem "type beat", nem reação.
bool ehFaixa(ItemVideo v) {
  final d = v.duracao;
  if (d != null && (d.inSeconds < 60 || d.inMinutes >= 10)) return false;
  return !_naoEhFaixa.hasMatch(simples(v.titulo));
}

final _enfeites = RegExp(
    r'\b(official|oficial|music|video|clipe|audio|lyrics?|visualizer|hd|hq|4k|'
    r'explicit|prod|by|remastered)\b');

/// A mesma música em clipe, áudio e letra vira uma só.
String chaveDaFaixa(ItemVideo v) {
  final limpo = v.titulo
      .replaceAll(RegExp(r'\([^)]*\)|\[[^\]]*\]'), ' ')
      .replaceAll(RegExp(r'\b(ft|feat)\b.*$', caseSensitive: false), ' ');
  var s = simples(limpo).replaceAll(_enfeites, ' ');
  final canal = simples(v.canal).replaceAll(RegExp(r' ?(vevo|topic)$'), '');
  // Títulos sem o artista ganham o nome do canal, para "Artista - Faixa" e
  // "Faixa" no canal dele baterem.
  if (canal.isNotEmpty && !s.contains(canal)) s = '$canal $s';
  s = s.replaceAll(RegExp(' +'), ' ').trim();
  return s.isEmpty ? v.id : s;
}

/// Nota de um vídeo: público, proximidade do ano escolhido e reforço.
double nota(ItemVideo v, Periodo p, DateTime agora, {double reforco = 0}) {
  final vistas = v.visualizacoes;
  var n = vistas == null ? 4.5 : log(vistas + 1) / ln10;
  if (!p.somente) {
    final f = FaixaDeData.ler(v.dataTexto, agora);
    if (f != null) {
      final meio = f.maisAntiga
          .add(Duration(days: f.maisNova.difference(f.maisAntiga).inDays ~/ 2));
      // "Até 2017" quer o clima de 2017, não de 2006.
      final anos = max(0, p.ano - meio.year);
      n -= min(anos * .35, 2.1);
    }
  }
  return n + reforco;
}

/// Ordena pela nota, tira repetidos e não deixa um canal dominar.
List<ItemVideo> ordenar(Map<ItemVideo, double> notas) {
  final itens = notas.keys.toList();
  final posicao = {for (final (i, v) in itens.indexed) v: i};
  int comparar(ItemVideo a, ItemVideo b) {
    final d = notas[b]!.compareTo(notas[a]!);
    return d != 0 ? d : posicao[a]!.compareTo(posicao[b]!);
  }

  itens.sort(comparar);
  final faixas = <String>{};
  final porCanal = <String, int>{};
  final ajustadas = <ItemVideo, double>{};
  for (final v in itens) {
    if (!faixas.add(chaveDaFaixa(v))) continue;
    final canal = simples(v.canal);
    final n = porCanal.update(canal, (x) => x + 1, ifAbsent: () => 0);
    ajustadas[v] = notas[v]! - n * .8;
  }
  final saida = ajustadas.keys.toList();
  return saida
    ..sort((a, b) {
      final d = ajustadas[b]!.compareTo(ajustadas[a]!);
      return d != 0 ? d : posicao[a]!.compareTo(posicao[b]!);
    });
}

final _palavraDeJogo = RegExp(
    r'\b(gameplays?|gamer|gamers|gaming|games|videogames?|video game|'
    r'playthrough|walkthrough|speedrun|lets play|detonado|esports|multiplayer|'
    r'single player|ps[1-5]|playstation|xbox|nintendo|steam|joguei|jogando|'
    r'jogamos|zerando|zerei|jogos)\b');

final _outroJogo = RegExp(
    r'\b(nfl|nba|nhl|mlb|ufc|futebol|football|soccer|gols?|brasileirao|'
    r'libertadores|champions league|premier league|la liga|copa|world cup|'
    r'olympics?|olympic games|olimpiadas?|rodada|melhores momentos|highlights|'
    r'hbo|squid games?|hunger games)\b');

/// É de videogame? "Jogo" sozinho não conta: também é futebol.
bool ehDeJogo(ItemVideo v, Iterable<String> conhecidos) {
  final tudo = simples('${v.titulo} ${v.canal}');
  // Jogo conhecido ganha: "Rocket League: melhores gols" é de videogame.
  if (conhecidos.any((j) => fala(v, j)) && !tudo.contains('hbo')) return true;
  return _palavraDeJogo.hasMatch(tudo) && !_outroJogo.hasMatch(tudo);
}

final _emPortugues = RegExp(
    r'\b(de|do|da|dos|das|com|para|pra|uma?|que|como|em|no|na|nos|nas|mais|'
    r'meu|minha|nao|sem|por|pelo|voce|eu|foi|muito|melhor|melhores|'
    r'part|clipe|oficial|jogando|joguei|comecando|novo|nova|episodio)\b');

final _emIngles = RegExp(
    r'\b(the|of|and|with|for|to|is|are|my|your|you|we|how|what|why|when|'
    r'this|that|in|on|at|from|his|her|was|have|get|got|playing|best|ever|new|'
    r'official|video|every|first|episode|walkthrough|lets)\b');

/// "pt", "en" ou `null` quando não dá para saber. É só uma pista: o YouTube
/// traduz para português alguns títulos de fora.
String? idiomaDe(String titulo) {
  final t = simples(titulo);
  final pt = _emPortugues.allMatches(t).length +
      (RegExp('[ãõçêâ]', caseSensitive: false).hasMatch(titulo) ? 2 : 0);
  final en = _emIngles.allMatches(t).length;
  if (pt == en) return null;
  return pt > en ? 'pt' : 'en';
}
