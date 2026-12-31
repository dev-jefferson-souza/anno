import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:videos/dados/catalogo.dart';
import 'package:videos/dados/filtro_ano.dart';
import 'package:videos/dados/fonte_de_videos.dart';
import 'package:videos/dados/fonte_explode.dart';
import 'package:videos/estado/guardado.dart';
import 'package:videos/player/restrito.dart';
import 'package:videos/recomendar/ordenar.dart';
import 'package:videos/recomendar/recomendador.dart';

import 'apoio.dart';

class _CatalogoDeVersoes extends CatalogoFalso {
  _CatalogoDeVersoes(this.porAno);

  final Map<int, List<ItemVideo>> porAno;
  final pedidos = <({String termo, Periodo periodo})>[];

  @override
  Future<Pagina<ItemVideo>> buscar(String termo, Periodo periodo,
      {Ordem ordem = Ordem.relevancia}) async {
    pedidos.add((termo: termo, periodo: periodo));
    return Pagina(porAno[periodo.ano] ?? const []);
  }
}

ItemVideo _musica(String id, String titulo, String canal) => ItemVideo(
      id: id,
      titulo: titulo,
      canal: canal,
      canalId: 'c$id',
      capa: Uri.parse('https://exemplo.test/$id'),
      duracao: const Duration(minutes: 3),
      dataTexto: '9 years ago',
      musica: true,
    );

void main() {
  group('reconhecimento de vídeo restrito por idade', () {
    test('reconhece confirm your age e não confunde com not a bot nem rede',
        () {
      expect(
        ehRestritoPorIdade(
          Exception('VideoUnplayableException: Reason: Sign in to confirm '
              'your age'),
        ),
        isTrue,
      );
      expect(
        ehRestritoPorIdade(const VideoRestritoPorIdade('JcWOSgImiRw')),
        isTrue,
      );
      expect(
        ehRestritoPorIdade(
          Exception('VideoUnplayableException: Reason: Sign in to confirm '
              "you're not a bot"),
        ),
        isFalse,
      );
      expect(
        ehRestritoPorIdade(Exception('SocketException: Failed host lookup')),
        isFalse,
      );
    });

    test('FonteExplode para na primeira recusa por idade', () async {
      var chamadas = 0;
      final fonte = FonteExplode(
        pedirManifesto: (id, cliente, {required precisaWatchPage}) async {
          chamadas++;
          throw Exception('Reason: Sign in to confirm your age');
        },
      );
      addTearDown(fonte.fechar);

      await expectLater(
        fonte.faixas('JcWOSgImiRw'),
        throwsA(isA<VideoRestritoPorIdade>()
            .having((e) => e.id, 'id', 'JcWOSgImiRw')),
      );
      expect(chamadas, 1);
    });

    test('FonteExplode para após duas recusas de bot com VerificacaoDeBot',
        () async {
      var chamadas = 0;
      final fonte = FonteExplode(
        pedirManifesto: (id, cliente, {required precisaWatchPage}) async {
          chamadas++;
          throw Exception("Reason: Sign in to confirm you're not a bot");
        },
      );
      addTearDown(fonte.fechar);

      await expectLater(
          fonte.faixas('7JGDWKJfgxQ'), throwsA(isA<VerificacaoDeBot>()));
      expect(chamadas, 2);
    });

    test('FonteExplode devolve VerificacaoDeBot se resto falhar depois de bot',
        () async {
      var chamadas = 0;
      final fonte = FonteExplode(
        pedirManifesto: (id, cliente, {required precisaWatchPage}) async {
          chamadas++;
          if (chamadas == 1) {
            throw Exception("Reason: Sign in to confirm you're not a bot");
          }
          throw Exception("Video 'wJGcwEv7838' is unavailable");
        },
      );
      addTearDown(fonte.fechar);

      await expectLater(
          fonte.faixas('wJGcwEv7838'), throwsA(isA<VerificacaoDeBot>()));
      expect(chamadas, 4);
    });

    test('FonteExplode ainda tenta todos os acessos em erro comum de rede',
        () async {
      var chamadas = 0;
      final fonte = FonteExplode(
        pedirManifesto: (id, cliente, {required precisaWatchPage}) async {
          chamadas++;
          throw Exception('SocketException: sem rede');
        },
      );
      addTearDown(fonte.fechar);

      await expectLater(fonte.faixas('7JGDWKJfgxQ'), throwsStateError);
      expect(chamadas, 4);
    });

    test('ehVerificacaoDeBot não confunde com confirmação de idade', () {
      expect(
        ehVerificacaoDeBot(
            Exception("Reason: Sign in to confirm you're not a bot")),
        isTrue,
      );
      expect(
        ehVerificacaoDeBot(Exception('Reason: Sign in to confirm your age')),
        isFalse,
      );
    });
  });

  group('outra versão e memória de vídeos restritos', () {
    test('escolhe versão - Topic ou áudio da mesma faixa e descarta lixo', () {
      final clipe = _musica(
          '10', 'XXXTENTACION - Look At Me! (Official Video)', 'XXXTENTACION');
      final slowed = _musica('11',
          'XXXTENTACION - Look At Me! (Slowed + Reverb)', 'Canal Qualquer');
      final audio =
          _musica('12', 'XXXTENTACION - Look At Me! (Audio)', 'XXXTENTACION');
      final topic = _musica('13', 'Look At Me!', 'XXXTENTACION - Topic');
      final outraMusica =
          _musica('14', 'XXXTENTACION - SAD! (Audio)', 'XXXTENTACION');

      final escolhida = escolherOutraVersao(
          clipe, [clipe, slowed, outraMusica, audio, topic]);
      expect(escolhida?.id, topic.id);

      final segunda = escolherOutraVersao(
        clipe,
        [clipe, slowed, outraMusica, audio, topic],
        ignorar: {topic.id},
      );
      expect(segunda?.id, audio.id);
    });

    test('mesmaFaixa reconhece canal VEVO sem espaço e canal Topic', () {
      final vevo = _musica('20', 'HUMBLE.', 'KendrickLamarVEVO');
      final topic = _musica('21', 'HUMBLE.', 'Kendrick Lamar - Topic');
      expect(mesmaFaixa(vevo, topic), isTrue);
    });

    test('Biblioteca guarda restritos, esconde nas recomendações e sobrevive',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final bib = Biblioteca(prefs);

      bib.marcarRestritoPorIdade('JcWOSgImiRw');
      expect(bib.restritoPorIdade('JcWOSgImiRw'), isTrue);
      expect(bib.escondido('JcWOSgImiRw'), isTrue);

      // Recomeçar gosto não apaga o que o YouTube bloqueou por idade.
      bib.recomecarGosto();
      expect(bib.restritoPorIdade('JcWOSgImiRw'), isTrue);
      expect(bib.escondido('JcWOSgImiRw'), isTrue);

      final bibRecarregada = Biblioteca(prefs);
      expect(bibRecarregada.restritoPorIdade('JcWOSgImiRw'), isTrue);
    });

    test('Recomendador.outraVersao ignora restritos e cai para ano atual',
        () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final bib = Biblioteca(prefs)..marcarRestritoPorIdade('31');

      final original = _musica(
          '30', 'Lil Skies - Nowadays (Official Music Video)', 'Lil Skies');
      final outroRestrito = _musica('31', 'Nowadays (Audio)', 'Lil Skies');
      final topicNovo = _musica('32', 'Nowadays', 'Lil Skies - Topic');
      final catalogo = _CatalogoDeVersoes({
        2017: [original, outroRestrito],
        DateTime.now().year: [original, outroRestrito, topicNovo],
      });
      final rec = Recomendador(catalogo, bib);

      final achada =
          await rec.outraVersao(original, const Periodo(2017, somente: true));
      expect(achada?.id, topicNovo.id);
      expect(catalogo.pedidos, hasLength(2));
    });
  });

  group('pulo automático e troca na fila', () {
    testWidgets('avança fila após 6s, inclusive com dois restritos seguidos',
        (t) async {
      final pulo = PuloDeRestrito();
      final fila = [
        item(1, 'Restrito 1'),
        item(2, 'Restrito 2'),
        item(3, 'Livre 3'),
      ];
      final restritos = {'1', '2'};
      var pedido = 0;
      var atual = 0;
      final tocados = <String>[];

      Future<void> tentar(int indice) async {
        final meu = ++pedido;
        atual = indice;
        final v = fila[indice];
        tocados.add(v.id);
        if (restritos.contains(v.id)) {
          pulo.agendar(
            vale: () => meu == pedido,
            pular: () async {
              if (atual + 1 < fila.length) await tentar(atual + 1);
            },
          );
        }
      }

      await tentar(0);
      expect(tocados, ['1']);
      await t.pump(const Duration(seconds: 5));
      expect(tocados, ['1']);
      await t.pump(const Duration(seconds: 1));
      expect(tocados, ['1', '2']);
      await t.pump(const Duration(seconds: 6));
      expect(tocados, ['1', '2', '3']);
      expect(pulo.agendado, isFalse);
    });

    testWidgets('cancelar ou mudar pedido impede o pulo automático', (t) async {
      final pulo = PuloDeRestrito();
      var pedido = 1;
      var pulou = 0;

      pulo.agendar(
        vale: () => pedido == 1,
        pular: () async => pulou++,
      );
      // Simula toque em "Outra versão" (cancela) e depois outra música.
      pulo.cancelar();
      await t.pump(const Duration(seconds: 10));
      expect(pulou, 0);

      pulo.agendar(
        vale: () => pedido == 1,
        pular: () async => pulou++,
      );
      pedido = 2;
      await t.pump(const Duration(seconds: 10));
      expect(pulou, 0);
    });

    test('substituirNaFila troca no mesmo lugar sem duplicar', () {
      final a = item(1, 'A');
      final b = item(2, 'B');
      final c = item(3, 'C');
      final alt = item(4, 'B audio');

      expect(
        [
          for (final v in substituirNaFila([a, b, c], b, alt)) v.id
        ],
        ['1', '4', '3'],
      );
      // Se a versão já estava mais adiante na fila, não fica duplicada.
      expect(
        [
          for (final v in substituirNaFila([a, b, c, alt], b, alt)) v.id
        ],
        ['1', '4', '3'],
      );
    });
  });
}
