import 'filtro_ano.dart';
import 'fonte_de_videos.dart';

/// "9 years ago" e "9y ago" viram "há 9 anos".
String? dataEmPortugues(String? texto) {
  final p = FaixaDeData.partes(texto);
  if (p == null) return null;
  final (n, un) = p;
  final (um, varios) = switch (un) {
    'second' => ('segundo', 'segundos'),
    'minute' => ('minuto', 'minutos'),
    'hour' => ('hora', 'horas'),
    'day' => ('dia', 'dias'),
    'week' => ('semana', 'semanas'),
    'month' => ('mês', 'meses'),
    _ => ('ano', 'anos'),
  };
  return 'há $n ${n == 1 ? um : varios}';
}

String tempo(Duration d) {
  final s = (d.inSeconds % 60).toString().padLeft(2, '0');
  final m = d.inMinutes % 60;
  if (d.inHours == 0) return '$m:$s';
  return '${d.inHours}:${m.toString().padLeft(2, '0')}:$s';
}

final _tituloDeMusica = RegExp(
    r'official (music )?(video|audio)|clipe oficial|v[ií]deo oficial|'
    r'[áa]udio oficial|lyric|visualizer|\(audio\)|\bprod\.',
    caseSensitive: false);

/// Usado no modo Automático, que abre música em áudio.
bool pareceMusica(ItemVideo v) =>
    v.musica ||
    v.canal.endsWith(' - Topic') ||
    v.canal.toUpperCase().endsWith('VEVO') ||
    _tituloDeMusica.hasMatch(v.titulo);

/// "3:05" ou "1:02:03". `null` para "LIVE", "SHORTS" ou vazio.
Duration? lerDuracao(String texto) {
  final partes = texto.trim().split(':').map(int.tryParse).toList();
  if (partes.length < 2 || partes.length > 3 || partes.contains(null)) {
    return null;
  }
  return Duration(seconds: partes.fold(0, (s, p) => s * 60 + p!));
}
