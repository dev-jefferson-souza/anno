/// Regras de período. Tudo aqui é puro, para poder testar sem rede.
class Periodo {
  const Periodo(this.ano,
      {this.somente = false, this.origem = Origem.todas});

  final int ano;

  /// `false`: até o ano. `true`: só o ano.
  final bool somente;

  /// De onde vem o que aparece no Início e em "A seguir".
  final Origem origem;

  bool get brasil => origem == Origem.brasil;
  bool get ingles => origem == Origem.ingles;

  DateTime get fim => DateTime.utc(ano + 1);
  DateTime? get inicio => somente ? DateTime.utc(ano) : null;

  String get rotulo => somente ? 'Só $ano' : 'Até $ano';

  /// Como aparece no Início.
  String get titulo => switch (origem) {
        Origem.todas => rotulo,
        Origem.brasil => '$rotulo, Brasil',
        Origem.ingles => '$rotulo, inglês',
      };

  Periodo com({int? ano, bool? somente, Origem? origem}) =>
      Periodo(ano ?? this.ano,
          somente: somente ?? this.somente, origem: origem ?? this.origem);

  @override
  bool operator ==(Object other) =>
      other is Periodo &&
      other.ano == ano &&
      other.somente == somente &&
      other.origem == origem;

  @override
  int get hashCode => Object.hash(ano, somente, origem);

  bool contem(DateTime data) {
    final d = data.toUtc();
    final i = inicio;
    return d.isBefore(fim) && (i == null || !d.isBefore(i));
  }

  String aplicarNaBusca(String termo) {
    final depois = somente ? ' after:${ano - 1}-12-31' : '';
    return '${termo.trim()} before:${ano + 1}-01-01$depois';
  }

  /// Chance, de 0 a 1, de uma data relativa cair no período.
  double chance(String? dataRelativa, DateTime agora) {
    final f = FaixaDeData.ler(dataRelativa, agora);
    if (f == null) return 0;
    final i = inicio;
    final de = i != null && i.isAfter(f.maisAntiga) ? i : f.maisAntiga;
    final ate = fim.isBefore(f.maisNova) ? fim : f.maisNova;
    final total = f.maisNova.difference(f.maisAntiga).inHours;
    if (total <= 0) return 0;
    return (ate.difference(de).inHours / total).clamp(0, 1).toDouble();
  }

  Decisao decidir(String? dataRelativa, DateTime agora) {
    final faixa = FaixaDeData.ler(dataRelativa, agora);
    if (faixa == null) return Decisao.duvida;
    final a = contem(faixa.maisAntiga);
    final b = contem(faixa.maisNova);
    if (a && b) return Decisao.dentro;
    if (!a && !b) {
      // Uma faixa larga pode engolir o ano inteiro sem encostar nas pontas.
      final i = inicio;
      final engole = i != null &&
          faixa.maisAntiga.isBefore(i) &&
          !faixa.maisNova.isBefore(fim);
      return engole ? Decisao.duvida : Decisao.fora;
    }
    return Decisao.duvida;
  }
}

enum Decisao { dentro, fora, duvida }

/// "9 years ago" quer dizer entre 9 e 10 anos atrás, não uma data exata.
class FaixaDeData {
  const FaixaDeData(this.maisAntiga, this.maisNova);

  final DateTime maisAntiga;
  final DateTime maisNova;

  // O YouTube manda "9 years ago", "9y ago" ou "há 9 anos".
  static final _ingles = RegExp(
    r'(\d+)\s*(seconds?|sec|s|minutes?|min|m|hours?|hr|h|days?|d|weeks?|wk|w|'
    r'months?|mo|years?|yr|y)\s+ago',
    caseSensitive: false,
  );
  static final _portugues = RegExp(
    r'há\s+(\d+)\s+(segundo|minuto|hora|dia|semana|m[eê]s|ano)',
    caseSensitive: false,
  );

  /// Quantidade e unidade: second, minute, hour, day, week, month ou year.
  static (int, String)? partes(String? texto) {
    if (texto == null) return null;
    final m = _ingles.firstMatch(texto) ?? _portugues.firstMatch(texto);
    if (m == null) return null;
    final un = m.group(2)!.toLowerCase();
    final nome = switch (un) {
      'ano' => 'year',
      'mês' || 'mes' => 'month',
      'semana' => 'week',
      'dia' => 'day',
      'hora' => 'hour',
      'minuto' || 'm' => 'minute',
      'segundo' => 'second',
      _ when un.startsWith('mo') => 'month',
      _ when un.startsWith('mi') => 'minute',
      _ when un.startsWith('y') => 'year',
      _ when un.startsWith('w') => 'week',
      _ when un.startsWith('d') => 'day',
      _ when un.startsWith('h') => 'hour',
      _ => 'second',
    };
    return (int.parse(m.group(1)!), nome);
  }

  static FaixaDeData? ler(String? texto, DateTime agora) {
    final p = partes(texto);
    if (p == null) return null;
    final (n, un) = p;
    final base = agora.toUtc();
    DateTime voltar(int q) => switch (un) {
          'year' => DateTime.utc(base.year - q, base.month, base.day),
          'month' => DateTime.utc(base.year, base.month - q, base.day),
          'week' => base.subtract(Duration(days: 7 * q)),
          'day' => base.subtract(Duration(days: q)),
          'hour' => base.subtract(Duration(hours: q)),
          'minute' => base.subtract(Duration(minutes: q)),
          _ => base.subtract(Duration(seconds: q)),
        };
    // Um dia de folga de cada lado cobre fuso e arredondamento.
    return FaixaDeData(
      voltar(n + 1).subtract(const Duration(days: 1)),
      voltar(n).add(const Duration(days: 1)),
    );
  }
}

/// De onde vêm os vídeos recomendados.
enum Origem {
  todas('Tudo'),
  brasil('Brasil'),
  ingles('Em inglês');

  const Origem(this.nome);
  final String nome;
}
