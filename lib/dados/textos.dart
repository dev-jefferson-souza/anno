import 'fonte_de_videos.dart';

final _relativa = RegExp(
    r'(\d+)\s+(second|minute|hour|day|week|month|year)s?\s+ago',
    caseSensitive: false);

/// "9 years ago" vira "há 9 anos".
String? dataEmPortugues(String? texto) {
  final m = texto == null ? null : _relativa.firstMatch(texto);
  if (m == null) return null;
  final n = int.parse(m.group(1)!);
  final (um, varios) = switch (m.group(2)!.toLowerCase()) {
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
