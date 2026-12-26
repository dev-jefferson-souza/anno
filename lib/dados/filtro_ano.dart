/// Regras de período. Tudo aqui é puro, para poder testar sem rede.
class Periodo {
  const Periodo(this.ano, {this.somente = false});

  final int ano;

  /// `false`: até o ano. `true`: só o ano.
  final bool somente;

  DateTime get fim => DateTime.utc(ano + 1);
  DateTime? get inicio => somente ? DateTime.utc(ano) : null;

  String get rotulo => somente ? 'Só $ano' : 'Até $ano';

  bool contem(DateTime data) {
    final d = data.toUtc();
    final i = inicio;
    return d.isBefore(fim) && (i == null || !d.isBefore(i));
  }

  String aplicarNaBusca(String termo) {
    final depois = somente ? ' after:${ano - 1}-12-31' : '';
    return '${termo.trim()} before:${ano + 1}-01-01$depois';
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

  static final _padrao = RegExp(
    r'(\d+)\s+(second|minute|hour|day|week|month|year)s?\s+ago|'
    r'há\s+(\d+)\s+(segundo|minuto|hora|dia|semana|m[eê]s|ano)',
    caseSensitive: false,
  );

  static FaixaDeData? ler(String? texto, DateTime agora) {
    final m = texto == null ? null : _padrao.firstMatch(texto);
    if (m == null) return null;
    final n = int.parse(m.group(1) ?? m.group(3)!);
    final un = switch ((m.group(2) ?? m.group(4)!).toLowerCase()) {
      'ano' => 'year',
      'mês' || 'mes' => 'month',
      'semana' => 'week',
      'dia' => 'day',
      'hora' => 'hour',
      'minuto' => 'minute',
      final x => x,
    };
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
