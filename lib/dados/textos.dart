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

final _vistas = RegExp(
    r'^([\d.,]+)\s*(mil|k|mi|m|bi|b)?\s*(de\s+)?(views?|visualiza)',
    caseSensitive: false);

/// "1,2 mi de visualizações", "3.4M views" ou "182.240.977 visualizações".
int? lerVistas(String texto) {
  final m = _vistas.firstMatch(texto.trim());
  if (m == null) return null;
  final un = m.group(2)?.toLowerCase();
  if (un == null) {
    return int.tryParse(m.group(1)!.replaceAll(RegExp('[.,]'), ''));
  }
  final n = double.tryParse(m.group(1)!.replaceAll(',', '.'));
  if (n == null) return null;
  return (n *
          switch (un) { 'mil' || 'k' => 1e3, 'mi' || 'm' => 1e6, _ => 1e9 })
      .round();
}
