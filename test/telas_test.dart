import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:videos/componentes/basicos.dart';
import 'package:videos/componentes/toque_duplo.dart';
import 'package:videos/componentes/video.dart';
import 'package:videos/dados/filtro_ano.dart';
import 'package:videos/dados/fonte_de_videos.dart';
import 'package:videos/dados/novidades.dart';
import 'package:videos/estado/guardado.dart';
import 'package:videos/player/reprodutor.dart';
import 'package:videos/telas/a_seguir.dart';
import 'package:videos/telas/player_audio.dart';

import 'apoio.dart';

void main() {
  setUpAll(carregarFontes);

  testWidgets('início, painel do ano e troca de período', (t) async {
    final b = await Bancada.montar(t);
    expect(find.text('Até 2017'), findsOneWidget);
    await b.foto('inicio');
    await b.tocarEm(find.text('Até 2017'));
    await b.foto('ano');
    await b.tocarEm(find.text('2015'));
    await b.tocarEm(find.text('Só esse ano'));
    final antes = b.catalogo.buscas;
    await b.tocarEm(find.text('Mostrar vídeos'));
    expect(find.text('Só 2015'), findsOneWidget);
    expect(b.catalogo.buscas, greaterThan(antes));
  });

  testWidgets('toca uma música, abre o player e troca o modo', (t) async {
    final b = await Bancada.montar(t);
    await b.tocarEm(find.text('Jocelyn Flores (Audio)'));
    expect(b.reprodutor.modo.value, Modo.audio);
    await b.foto('tocando');
    await b.tocarEm(find.text('XXXTENTACION').last);
    expect(find.text('XO TOUR Llif3'), findsOneWidget);
    await b.foto('player_audio');
    await b.tocarEm(find.bySemanticsLabel('Repetir desligado'));
    expect(b.reprodutor.repetir.value, Repetir.fila);
    await b.tocarEm(find.bySemanticsLabel('Velocidade 1x'));
    await b.tocarEm(find.text('1,25x'));
    expect(b.reprodutor.velocidade.value, 1.25);
    await b.tocarEm(find.bySemanticsLabel('Timer para dormir'));
    await b.foto('timer');
    await b.tocarEm(find.text('30 min'));
    expect(b.reprodutor.dormirEm.value, isNotNull);
    await b.assentar();
    // Passar o dedo na capa troca a música, e voltar também.
    await t.fling(find.byType(PageView), const Offset(-260, 0), 900);
    await b.assentar();
    expect(b.reprodutor.atual.value!.id, '1');
    await b.foto('player_audio_passou');
    await t.fling(find.byType(PageView), const Offset(260, 0), 900);
    await b.assentar();
    expect(b.reprodutor.atual.value!.id, '0');
    await b.tocarEm(find.bySemanticsLabel('Mudar para vídeo'));
    expect(b.reprodutor.modo.value, Modo.video);
    await b.foto('player_video');
    await b.tocarEm(find.bySemanticsLabel('Qualidade: Automática, 720p'));
    await b.foto('qualidade');
    await b.tocarEm(find.text('1080p'));
    expect(b.anno.ajustes.qualidade, 1080);
    expect(find.bySemanticsLabel('Qualidade: 1080p'), findsOneWidget);
    await b.tocarEm(find.bySemanticsLabel('Tela cheia'));
    await b.foto('tela_cheia');
    await b.tocarEm(find.bySemanticsLabel('Favoritar').last);
    expect(b.anno.biblioteca.ehFavorito('0'), isTrue);
    await b.tocarEm(find.bySemanticsLabel('Tirar dos favoritos').last);
    await b.tocarEm(find.bySemanticsLabel('Adicionar à playlist').last);
    expect(find.text('Nova playlist'), findsOneWidget);
    await b.tocarEm(find.text('Pronto'));
    await b.tocarEm(find.bySemanticsLabel('Qualidade: 1080p').last);
    await b.tocarEm(find.text('480p'));
    expect(b.anno.ajustes.qualidade, 480);
    await b.tocarEm(find.bySemanticsLabel('Sair da tela cheia'));
    await b.tocarEm(find.text('Comentários'));
    expect(find.text('Botei no repeat e não consigo parar.'), findsOneWidget);
    await b.foto('comentarios');
    await b.tocarEm(find.bySemanticsLabel('Favoritar'));
    expect(b.anno.biblioteca.ehFavorito('0'), isTrue);
    await b.tocarEm(find.bySemanticsLabel('Próximo').last);
    expect(b.reprodutor.atual.value!.id, '1');
  });

  testWidgets('game abre em vídeo no Automático', (t) async {
    final b = await Bancada.montar(t);
    await b.tocarEm(find.byType(CartaoDeDestaque));
    expect(b.reprodutor.modo.value, Modo.video);
  });

  testWidgets('toque duplo adianta, volta e soma os seguidos', (t) async {
    final b = await Bancada.montar(t);
    await b.tocarEm(find.byType(CartaoDeDestaque));
    if (find.byType(ToqueDuplo).evaluate().isEmpty) {
      await b.tocarEm(find.text(b.reprodutor.atual.value!.titulo).last);
    }
    Future<void> toques(int quantos, double lado) async {
      final area = t.getRect(find.byType(ToqueDuplo));
      final ponto = Offset(area.left + area.width * lado, area.center.dy);
      for (var i = 0; i < quantos; i++) {
        await t.tapAt(ponto);
        await t.pump(const Duration(milliseconds: 90));
      }
    }

    int segundos() => b.reprodutor.posicao.value.inSeconds;
    expect(segundos(), 46);
    await toques(1, .75);
    await b.assentar();
    expect(segundos(), 46, reason: 'um toque só não pula');
    await toques(2, .75);
    expect(segundos(), 56);
    await toques(2, .75);
    expect(segundos(), 76);
    await t.pump(const Duration(milliseconds: 250));
    expect(find.text('30 s'), findsWidgets);
    await b.foto('toque_duplo');
    await b.assentar();
    await toques(2, .25);
    expect(segundos(), 66);
    await b.assentar();
    // Não passa do fim nem do começo.
    await toques(9, .75);
    expect(segundos(), 118);
    await b.assentar();

    await b.tocarEm(find.bySemanticsLabel('Tela cheia'));
    await toques(2, .25);
    expect(segundos(), 108);
    await t.pump(const Duration(milliseconds: 250));
    await b.foto('toque_duplo_cheia');
    await b.assentar();
    expect(find.bySemanticsLabel('Sair da tela cheia'), findsOneWidget);
  });

  testWidgets('busca com sugestões e resultado', (t) async {
    final b = await Bancada.montar(t);
    await b.tocarEm(find.bySemanticsLabel('Busca'));
    await t.enterText(find.byType(TextField), 'minecraft');
    await b.assentar();
    await b.foto('sugestoes');
    await b.tocarEm(find.text('minecraft 2017'));
    expect(find.text('Hollow Knight: começo da jornada'), findsOneWidget);
    await b.foto('busca');
    expect(b.anno.biblioteca.buscas, ['minecraft 2017']);
  });

  testWidgets('categorias: liga, cria e salva', (t) async {
    final b = await Bancada.montar(t, primeiraVez: true);
    expect(find.text('Do que você gosta?'), findsOneWidget);
    await b.foto('gostos');
    await b.tocarEm(find.text('Carros'));
    await t.enterText(find.byType(TextField), 'rap nacional');
    await b.tocarEm(find.bySemanticsLabel('Criar categoria'));
    await b.tocarEm(find.text('Pronto'));
    final nomes = [for (final c in b.anno.ajustes.ligadas) c.nome];
    expect(nomes, containsAll(['Carros', 'rap nacional']));
  });

  testWidgets('ajustes mudam tema e tamanho na hora', (t) async {
    final b = await Bancada.montar(t);
    await b.tocarEm(find.bySemanticsLabel('Ajustes'));
    await b.foto('ajustes');
    await b.tocarEm(find.text('Claro'));
    await b.tocarEm(find.bySemanticsLabel('Mínimo'));
    expect(b.anno.ajustes.tamanho, Tamanho.minimo);
    await t.tapAt(const Offset(195, 40));
    await b.assentar();
    await b.foto('inicio_claro_minimo');
  });

  testWidgets('sem internet explica e deixa tentar de novo', (t) async {
    final b = await Bancada.montar(t,
        preparar: (c) => c.falha = Exception('SocketException: sem rede'));
    expect(find.text('Sem conexão com a internet.'), findsWidgets);
    b.catalogo.falha = null;
    await b.tocarEm(find.text('Tentar de novo').first);
    expect(find.textContaining('Cuphead'), findsWidgets);
  });

  testWidgets('favoritos e canal', (t) async {
    final b = await Bancada.montar(t);
    b.anno.biblioteca
      ..alternarFavorito(musicas[0])
      ..alternarFavorito(outros[1]);
    await b.tocarEm(find.bySemanticsLabel('Sua lista'));
    await b.foto('favoritos');
    await t.longPress(find.text('Hollow Knight: começo da jornada'));
    await b.assentar();
    await b.foto('opcoes');
    await b.tocarEm(find.text('Ver Canal de exemplo'));
    expect(find.bySemanticsLabel('Voltar'), findsOneWidget);
    await b.foto('canal');
  });

  testWidgets('do player, os três pontos levam ao canal', (t) async {
    final b = await Bancada.montar(t);
    await b.anno.tocar(musicas[1], musicas);
    await b.assentar();
    await b.tocarEm(find.text('Lil Skies').last);
    await b.tocarEm(find.bySemanticsLabel('Opções'));
    await b.tocarEm(find.text('Ver Lil Skies'));
    expect(find.bySemanticsLabel('Fechar player'), findsNothing);
    expect(find.bySemanticsLabel('Voltar'), findsOneWidget);
    expect(find.text('Hollow Knight: começo da jornada'), findsOneWidget);
    // Item antigo, salvo sem saber de quem é.
    b.anno.canal.value = null;
    await b.assentar();
    await b.anno.tocar(
        ItemVideo(
            id: '3',
            titulo: 'Sem dono',
            canal: 'Alguém',
            capa: Uri.parse('https://exemplo.test/3')),
        const []);
    await b.assentar();
    await b.tocarEm(find.text('Alguém').last);
    await b.tocarEm(find.bySemanticsLabel('Ver Alguém'));
    expect(b.anno.canal.value?.id, 'dono');
  });

  testWidgets('rolar a lista encolhe a capa sem animar a entrada', (t) async {
    final b = await Bancada.montar(t);
    await b.anno.tocar(musicas[0], musicas);
    await b.assentar();
    await b.tocarEm(find.text('XXXTENTACION').last);
    final antes = t.element(find.byType(PageView));
    double altura() => t.getSize(find.byType(CapasQueEncolhem)).height;
    final cheia = altura();
    await t.drag(find.text('XO TOUR Llif3'), const Offset(0, -160));
    await t.pump();
    // Mesmo elemento o tempo todo: só o tamanho muda.
    for (var i = 0; i < 5; i++) {
      await t.pump(const Duration(milliseconds: 100));
      expect(t.element(find.byType(PageView)), same(antes));
    }
    await b.assentar();
    expect(altura(), lessThan(cheia / 2));
    await b.foto('player_audio_rolado');
  });

  testWidgets('"Para ouvir" não anda sozinha ao rolar o início', (t) async {
    final b = await Bancada.montar(t);
    final tela = find.byKey(const PageStorageKey('tudo'));
    ScrollPosition faixa() => t
        .state<ScrollableState>(find
            .descendant(
                of: tela,
                matching: find.byWidgetPredicate((w) =>
                    w is Scrollable && w.axisDirection == AxisDirection.right))
            .first)
        .position;
    Future<void> descerEVoltar() async {
      await t.drag(tela, const Offset(0, -1500));
      await b.assentar();
      expect(find.text('Para ouvir'), findsNothing);
      // Como o dedo: a faixa volta a existir no meio do caminho.
      await t.timedDrag(
          tela, const Offset(0, 1500), const Duration(milliseconds: 600));
      await b.assentar();
    }

    await descerEVoltar();
    expect(faixa().pixels, 0);
    // E onde a pessoa deixou, fica.
    faixa().jumpTo(120);
    await descerEVoltar();
    expect(faixa().pixels, 120);
  });

  testWidgets('playlist: cria pelo vídeo, ordena, tira e apaga', (t) async {
    final b = await Bancada.montar(t);
    await t.longPress(find.text('Jocelyn Flores (Audio)'));
    await b.assentar();
    await b.tocarEm(find.text('Adicionar à playlist'));
    await t.enterText(find.byType(TextField), 'Viagem');
    await b.tocarEm(find.bySemanticsLabel('Criar playlist'));
    await b.foto('playlist_adicionar');
    await b.tocarEm(find.text('Pronto'));
    final bib = b.anno.biblioteca;
    final id = bib.playlists.single.id;
    expect(bib.playlists.single.nome, 'Viagem');
    expect(bib.playlists.single.itens.single.id, '0');
    for (final v in [...musicas.skip(1), outros[1]]) {
      bib.alternarNaPlaylist(id, v);
    }

    await b.tocarEm(find.bySemanticsLabel('Sua lista'));
    await b.tocarEm(find.text('Playlists'));
    await b.foto('playlists');
    await b.tocarEm(find.text('Viagem'));
    await b.foto('playlist');

    // Arrasta a primeira para o terceiro lugar.
    final alca =
        find.bySemanticsLabel(RegExp(r'Mover Jocelyn Flores')).hitTestable();
    final dedo = await t.startGesture(t.getCenter(alca));
    for (var i = 0; i < 10; i++) {
      await dedo.moveBy(const Offset(0, 21));
      await t.pump(const Duration(milliseconds: 30));
    }
    await b.foto('playlist_arrastando');
    await dedo.up();
    await b.assentar();
    expect([for (final v in bib.playlist(id)!.itens) v.id].take(3),
        ['1', '2', '0']);

    await b.tocarEm(find.text('Tocar'));
    expect(b.reprodutor.atual.value!.id, '1');
    expect(b.reprodutor.fila.value.length, 5);

    // Sobrevive a fechar o app.
    final salvas = Biblioteca(await SharedPreferences.getInstance());
    expect(salvas.playlist(id)!.itens.length, 5);

    await b.tocarEm(find.bySemanticsLabel('Opções da playlist'));
    await b.tocarEm(find.text('Apagar playlist'));
    await b.tocarEm(find.text('Apagar'));
    expect(bib.playlists, isEmpty);
    expect(find.text('Nova playlist'), findsOneWidget);
  });

  for (final tamanho in [Tamanho.minimo, Tamanho.padrao]) {
    testWidgets('categorias: segurar e arrastar, ${tamanho.nome}', (t) async {
      final b = await Bancada.montar(t, guardado: {'tamanho': tamanho.name});
      final mais = find.bySemanticsLabel('Escolher categorias');
      await t.ensureVisible(mais);
      await b.assentar();
      await b.tocarEm(mais);
      final dedo =
          await t.startGesture(t.getCenter(find.text('Vlogs').hitTestable()));
      await t.pump(const Duration(milliseconds: 700));
      final alvo = t.getCenter(find.text('Música').hitTestable());
      await dedo.moveTo(alvo);
      await t.pump(const Duration(milliseconds: 60));
      if (tamanho == Tamanho.padrao) await b.foto('categorias_arrastando');
      await dedo.up();
      await b.assentar();
      expect([for (final c in b.anno.ajustes.ligadas) c.id],
          ['vlogs', 'musica', 'games', 'humor', 'filmes']);
      // Tocar continua tirando do Início.
      await b.tocarEm(find.text('Vlogs').hitTestable());
      expect(b.anno.ajustes.ligadas.first.id, 'musica');
    });
  }

  testWidgets('filtro do Brasil: liga no painel do ano e fica salvo',
      (t) async {
    final b = await Bancada.montar(t);
    await b.tocarEm(find.bySemanticsLabel(RegExp('Mudar o ano')));
    await b.tocarEm(find.text('Brasil'));
    await b.foto('ano_brasil');
    await b.tocarEm(find.text('Mostrar vídeos'));
    expect(find.text('Até 2017, Brasil'), findsOneWidget);
    // Os canais do teste não têm país: a tela avisa em vez de ficar preta.
    expect(find.text('Nada encontrado com esse filtro.'), findsOneWidget);
    await b.foto('inicio_brasil');
    final salvos = Ajustes(await SharedPreferences.getInstance());
    expect(salvos.periodo, const Periodo(2017, origem: Origem.brasil));
  });

  testWidgets('compartilhar manda o título e o link', (t) async {
    final enviados = <Object?>[];
    const canal = MethodChannel('dev.fluttercommunity.plus/share');
    t.binding.defaultBinaryMessenger.setMockMethodCallHandler(canal, (c) async {
      enviados.add((c.arguments as Map)['text']);
      return '';
    });
    final b = await Bancada.montar(t);
    await t.longPress(find.text('Jocelyn Flores (Audio)'));
    await b.assentar();
    await b.foto('opcoes');
    await b.tocarEm(find.text('Compartilhar'));
    expect(enviados, ['Jocelyn Flores (Audio)\nhttps://youtu.be/0']);
  });

  testWidgets('gosto: marca, recomeça e aparece nos três pontos', (t) async {
    final b = await Bancada.montar(t);
    await t.longPress(find.text('Jocelyn Flores (Audio)'));
    await b.assentar();
    await b.foto('opcoes');
    await b.tocarEm(find.text('Menos assim'));
    expect(b.anno.biblioteca.gostoDe('XXXTENTACION'), -1);
    await t.pump(const Duration(seconds: 2));
    await b.assentar();

    await b.tocarEm(find.bySemanticsLabel('Ajustes'));
    await b.tocarEm(find.text('Ajustar ao meu gosto'));
    await b.tocarEm(find.bySemanticsLabel('Trap'));
    expect(b.anno.biblioteca.gostoDe('genero:trap'), 1);
    await b.foto('gosto');
    await b.tocarEm(find.text('Recomeçar do zero'));
    await b.tocarEm(find.text('Recomeçar'));
    expect(b.anno.biblioteca.gostos, isEmpty);
  });

  testWidgets('lista diz quando acaba', (t) async {
    final b = await Bancada.montar(t);
    await b.tocarEm(find.text('Games').first);
    await t.scrollUntilVisible(
        find.textContaining(RegExp('chegou ao fim|difícil achar')), 300,
        scrollable: find.byType(Scrollable).last);
    await b.assentar();
    await b.foto('fim_da_lista');
  });

  testWidgets('mais vistos: só dentro da categoria, e fica salvo', (t) async {
    final b = await Bancada.montar(t);
    expect(find.text('Mais vistos'), findsNothing);
    await b.tocarEm(find.text('Games').first);
    await b.tocarEm(find.text('Mais vistos'));
    expect(b.anno.ajustes.maisVistos, isTrue);
    Etiqueta aba(String t) => b.t.widget(
        find.ancestor(of: find.text(t), matching: find.byType(Etiqueta)));
    expect(aba('Mais vistos').ativa, isTrue);
    expect(aba('Recomendados').ativa, isFalse);
    expect(find.textContaining('GTA V'), findsWidgets);
    await b.foto('mais_vistos');
    expect(Ajustes(await SharedPreferences.getInstance()).maisVistos, isTrue);
  });

  testWidgets('comentários em tela cheia, com respostas', (t) async {
    final b = await Bancada.montar(t);
    await b.anno.tocar(musicas[1], musicas);
    await b.assentar();
    await b.tocarEm(find.text('Lil Skies').last);
    expect(find.bySemanticsLabel('Comentários em tela cheia'), findsNothing);
    await b.tocarEm(find.text('Comentários'));
    await b.tocarEm(find.bySemanticsLabel('Comentários em tela cheia'));
    expect(find.text('852 mil'), findsOneWidget);
    // Só quem tem resposta mostra o botão.
    expect(find.text('Ver respostas'), findsOneWidget);
    await b.tocarEm(find.bySemanticsLabel('Ver respostas'));
    expect(find.text('Obrigado por ouvir!'), findsOneWidget);
    await b.foto('comentarios_cheio');
    await b.tocarEm(find.bySemanticsLabel('Esconder respostas'));
    expect(find.text('Obrigado por ouvir!'), findsNothing);
    await b.tocarEm(find.bySemanticsLabel('Fechar comentários'));
    await b.foto('comentarios_metade');
    expect(find.bySemanticsLabel('Fechar player'), findsOneWidget);
  });

  testWidgets('tema claro', (t) async {
    final b = await Bancada.montar(t, guardado: {'escuro': false});
    await b.anno.tocar(musicas[1], musicas);
    await b.assentar();
    await b.foto('claro_inicio');
    await b.tocarEm(find.text('Lil Skies').last);
    await b.foto('claro_player');
    // Com a capa parada, o fundo desfocado vira imagem. Tem que ficar igual.
    await b.assentar();
    await b.assentar();
    expect(
        t
            .widget<SnapshotWidget>(find.byType(SnapshotWidget))
            .controller
            .allowSnapshotting,
        isTrue);
    await b.foto('claro_player_guardado');
    await b.tocarEm(find.bySemanticsLabel('Timer para dormir'));
    await b.foto('claro_folha');
  });

  // Nada pode estourar em celular pequeno, em nenhum tamanho.
  for (final tamanho in Tamanho.values) {
    testWidgets('cabe em 360x640 no tamanho ${tamanho.nome}', (t) async {
      final b = await Bancada.montar(t,
          tela: const Size(360, 640), guardado: {'tamanho': tamanho.name});
      await b.tocarEm(find.bySemanticsLabel('Ajustes'));
      await t.tapAt(const Offset(180, 8));
      await b.assentar();
      await b.anno.tocar(musicas[1], musicas);
      await b.assentar();
      await b.tocarEm(find.text('Lil Skies').last);
      await b.foto('pequeno_${tamanho.name}');
      await b.tocarEm(find.bySemanticsLabel('Mudar para vídeo'));
      expect(t.takeException(), isNull);
    });
  }

  testWidgets('ajustes mostra a versão e abre o que mudou', (t) async {
    final b = await Bancada.montar(t);
    await b.tocarEm(find.bySemanticsLabel('Ajustes'));
    expect(find.text('O que mudou'), findsOneWidget);
    expect(find.textContaining('Versão $versaoDoApp'), findsOneWidget);
    await b.tocarEm(find.text('O que mudou'));
    await b.foto('novidades');
    expect(find.text('v$versaoDoApp'), findsOneWidget);
    expect(find.text('v0.2.0'), findsOneWidget);
    expect(find.text('v0.1.0'), findsOneWidget);
  });

  testWidgets('A seguir: segurar e arrastar muda a fila', (t) async {
    final b = await Bancada.montar(t);
    await b.anno.tocar(musicas.first, [...musicas, ...outros]);
    await b.assentar();
    await b.tocarEm(find.text('XXXTENTACION').last);
    List<String> fila() => [for (final v in proximos(b.reprodutor)) v.id];
    expect(fila().take(3), ['1', '2', '3']);

    Future<void> arrastar(Offset de, {required bool segurando}) async {
      final dedo = await t.startGesture(de);
      if (segurando) await t.pump(const Duration(milliseconds: 600));
      for (var i = 0; i < 10; i++) {
        await dedo.moveBy(const Offset(0, 9));
        await t.pump(const Duration(milliseconds: 30));
      }
      if (segurando) await b.foto('a_seguir_arrastando');
      await dedo.up();
      await b.assentar();
    }

    // Pela linha, segurando.
    await arrastar(t.getCenter(find.textContaining('Nowadays').first),
        segurando: true);
    expect(fila().take(3), ['2', '1', '3']);
    // E direto pela alça.
    await arrastar(t.getCenter(find.bySemanticsLabel('Mover XO TOUR Llif3')),
        segurando: false);
    expect(fila().take(3), ['1', '2', '3']);
    expect(b.reprodutor.fila.value.first.id, '0');

    // Segurar e soltar no lugar ainda abre as opções.
    await t.longPress(find.textContaining('Nowadays').first);
    await b.assentar();
    expect(find.text('Compartilhar'), findsOneWidget);
    expect(fila().take(3), ['1', '2', '3']);
  });

  testWidgets('A seguir mostra a fila inteira', (t) async {
    final b = await Bancada.montar(t);
    final longa = [
      for (var i = 100; i < 140; i++) item(i, 'Faixa número $i', 'Canal $i')
    ];
    await b.anno.tocar(longa.first, longa);
    await b.assentar();
    await b.tocarEm(find.text('Canal 100').last);
    await t.scrollUntilVisible(find.text('Faixa número 139'), 400,
        scrollable: find
            .descendant(
                of: find.byType(ListaASeguir),
                matching: find.byType(Scrollable))
            .first,
        maxScrolls: 60);
    expect(find.text('Faixa número 139'), findsOneWidget);
    await b.assentar();
  });

  testWidgets('A seguir em tela cheia acompanha a música', (t) async {
    final b = await Bancada.montar(t);
    await b.anno.tocar(musicas.first, [...musicas, ...outros]);
    await b.assentar();
    await b.tocarEm(find.text('XXXTENTACION').last);
    await b.tocarEm(find.bySemanticsLabel('A seguir em tela cheia'));
    expect(find.text('Tocando ${musicas.first.titulo}'), findsOneWidget);
    await b.foto('a_seguir_cheio');
    await b.reprodutor.skipToNext();
    await b.assentar();
    expect(find.text('Tocando ${musicas[1].titulo}'), findsOneWidget);
    expect(find.text('XO TOUR Llif3'), findsOneWidget);
    await b.tocarEm(find.bySemanticsLabel('Fechar A seguir'));
    expect(find.bySemanticsLabel('Fechar player'), findsOneWidget);
  });

  group('não quero ver isso', () {
    Future<void> esconder(Bancada b, Finder qual) async {
      await b.t.longPress(qual);
      await b.assentar();
      await b.tocarEm(find.text('Não quero ver isso'));
    }

    testWidgets('sai da categoria na hora, e desfazer devolve', (t) async {
      final b = await Bancada.montar(t);
      b.anno.inicio.categoria = 'games';
      await b.assentar();
      final qual = find.textContaining('Hollow Knight');
      final antes = t.getTopLeft(qual);
      final vizinho = find.textContaining('Rocket League');
      final altura = t.getTopLeft(vizinho).dy;
      await esconder(b, qual);
      expect(qual, findsNothing);
      expect(t.getTopLeft(vizinho).dy, lessThan(altura));
      await b.foto('nao_quero_ver');
      await b.tocarEm(find.text('Desfazer'));
      expect(t.getTopLeft(qual), antes);
      expect(b.anno.biblioteca.escondido('5'), isFalse);
    });

    testWidgets('sai do destaque do Início', (t) async {
      final b = await Bancada.montar(t);
      final v = b.anno.inicio
          .lista(b.anno.ajustes.ligadas.firstWhere((c) => !c.ehMusica))
          .itens
          .first;
      await esconder(b, find.text(v.titulo).first);
      expect(find.text(v.titulo), findsNothing);
    });

    testWidgets('sai de A seguir, da fila e volta ao lugar', (t) async {
      final b = await Bancada.montar(t);
      await b.anno.tocar(musicas.first, musicas);
      await b.assentar();
      await b.tocarEm(find.text('XXXTENTACION').last);
      List<String> fila() => [for (final v in b.reprodutor.fila.value) v.id];
      final antes = fila();
      await esconder(b, find.text('XO TOUR Llif3').first);
      expect(find.text('XO TOUR Llif3'), findsNothing);
      expect(fila(), isNot(contains('2')));
      await b.tocarEm(find.text('Desfazer'));
      expect(fila(), antes);
    });

    testWidgets('continua na busca', (t) async {
      final b = await Bancada.montar(t);
      b.anno.biblioteca.esconder('5');
      await b.assentar();
      await b.tocarEm(find.bySemanticsLabel('Busca'));
      await t.enterText(find.byType(TextField), 'minecraft');
      await b.assentar();
      await b.tocarEm(find.text('minecraft 2017'));
      expect(find.textContaining('Hollow Knight'), findsWidgets);
    });
  });

  testWidgets('vídeo restrito por idade mostra aviso certo e Outra versão',
      (t) async {
    final b = await Bancada.montar(t);
    await b.anno.tocar(musicas.first, musicas);
    await b.assentar();
    await b.tocarEm(find.text('XXXTENTACION').last);

    b.reprodutor
      ..restritoPorIdade.value = true
      ..erro.value = 'Vídeo 0 restrito por idade.';
    await b.assentar();
    expect(find.text('Este vídeo é restrito por idade.'), findsOneWidget);
    expect(find.text('Outra versão'), findsOneWidget);
    expect(find.text('Abrir no YouTube'), findsOneWidget);
    await b.foto('player_restrito_idade');

    await b.tocarEm(find.text('Outra versão'));
    expect(b.reprodutor.tentativasDeOutraVersao, 1);

    // Em vídeo que não é música, não oferece "Outra versão".
    await b.anno.tocar(outros.last, outros);
    b.reprodutor
      ..restritoPorIdade.value = true
      ..erro.value = 'Vídeo 8 restrito por idade.';
    await b.assentar();
    expect(find.text('Este vídeo é restrito por idade.'), findsOneWidget);
    expect(find.text('Outra versão'), findsNothing);
    expect(find.text('Abrir no YouTube'), findsOneWidget);

    // Bloqueio temporário por rede/bot avisa claramente sem "Outra versão".
    b.reprodutor
      ..restritoPorIdade.value = false
      ..verificacaoDeBot.value = true
      ..erro.value = 'O YouTube pediu verificação nesta rede.';
    await b.assentar();
    expect(
        find.text('O YouTube pediu verificação nesta rede. '
            'Troque de Wi-Fi ou tente depois.'),
        findsOneWidget);
    expect(find.text('Outra versão'), findsNothing);
    expect(find.text('Abrir no YouTube'), findsOneWidget);

    // Erro comum mantém a mensagem antiga, sem "Outra versão".
    b.reprodutor
      ..restritoPorIdade.value = false
      ..verificacaoDeBot.value = false
      ..erro.value = 'SocketException: sem rede';
    await b.assentar();
    expect(find.text('Não consegui tocar este.'), findsOneWidget);
    expect(find.text('Outra versão'), findsNothing);
    expect(find.text('Abrir no YouTube'), findsOneWidget);
  });
}
