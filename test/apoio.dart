import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:videos/app.dart';
import 'package:videos/componentes/capa.dart';
import 'package:videos/dados/catalogo.dart';
import 'package:videos/dados/filtro_ano.dart';
import 'package:videos/dados/fonte_de_videos.dart';
import 'package:videos/estado/anno.dart';
import 'package:videos/estado/guardado.dart';
import 'package:videos/player/reprodutor.dart';

const _capas = [
  '00', '01', '02', '03', '05', '08', '09', '10', '11', '12', '14', '15' //
];
final _imagens = [
  for (final c in _capas)
    MemoryImage(File('test/capas/capa$c.jpg').readAsBytesSync())
];

ItemVideo item(int i, String titulo, [String canal = 'Canal de exemplo']) =>
    ItemVideo(
      id: '$i',
      titulo: titulo,
      canal: canal,
      canalId: 'c$i',
      capa: Uri.parse('https://exemplo.test/$i'),
      duracao: Duration(seconds: 119 + i * 37),
      dataTexto: '${9 + i % 4} years ago',
    );

final musicas = [
  item(0, 'Jocelyn Flores (Audio)', 'XXXTENTACION'),
  item(1, 'Lil Skies - Nowadays ft. Landon Cube (Official Music Video)',
      'Lil Skies'),
  item(2, 'XO TOUR Llif3', 'LIL UZI VERT'),
  item(3, 'HUMBLE.', 'Kendrick Lamar'),
];
final outros = [
  item(
      4, 'Cuphead: passando da primeira ilha sem perder nenhuma vida, parte 1'),
  item(5, 'Hollow Knight: começo da jornada'),
  item(6, 'Rocket League: melhores gols'),
  item(7, 'Minecraft: a primeira noite'),
  item(8, 'GTA V: volta por Los Santos'),
];

class CatalogoFalso implements Catalogo {
  Object? falha;
  bool vazio = false;
  int buscas = 0;

  @override
  Future<Pagina<ItemVideo>> buscar(String termo, Periodo periodo,
      {Ordem ordem = Ordem.relevancia}) async {
    buscas++;
    if (falha != null) throw falha!;
    if (vazio) return const Pagina([]);
    return Pagina(RegExp('clipe|music|músicas|rap|jocelyn').hasMatch(termo)
        ? musicas
        : outros);
  }

  @override
  Future<Pagina<ItemVideo>>? continuarBusca(
          String continuacao, Periodo periodo) =>
      null;

  @override
  Future<List<String>> sugestoes(String inicio) async =>
      ['$inicio 2017', '$inicio ao vivo'];

  @override
  Future<List<ItemVideo>> relacionados(ItemVideo item, Periodo p) async =>
      [...musicas, ...outros].where((v) => v.id != item.id).toList();

  @override
  Future<Pagina<ItemVideo>> canal(String id, String nome, Periodo p) async =>
      Pagina(outros);

  @override
  Future<({String id, String nome})?> donoDe(ItemVideo item) async =>
      (id: 'dono', nome: item.canal);

  final paisesPedidos = <String>[];
  Map<String, String> paises = {};

  @override
  Future<String> paisDoCanal(String canalId) async {
    paisesPedidos.add(canalId);
    return paises[canalId] ?? '';
  }

  @override
  Future<Pagina<Comentario>> comentarios(ItemVideo item, Periodo p) async =>
      Pagina([
        Comentario('@ana', 'Botei no repeat e não consigo parar.', 'há 9 anos',
            curtidas: '852 mil',
            respostas: () async => const Pagina([
                  Comentario('@canal', 'Obrigado por ouvir!', 'há 9 anos',
                      curtidas: '3', doCanal: true),
                  Comentario('@bia', 'Eu também.', 'há 9 anos'),
                ])),
        const Comentario(
            '@leo', 'Quem mais veio pela indicação de um amigo?', 'há 9 anos'),
      ]);
}

class ReprodutorFalso implements Reprodutor {
  @override
  final ValueNotifier<ItemVideo?> atual = ValueNotifier(null);
  @override
  final ValueNotifier<List<ItemVideo>> fila = ValueNotifier(const []);
  @override
  final ValueNotifier<Modo> modo = ValueNotifier(Modo.audio);
  @override
  final ValueNotifier<bool> tocando = ValueNotifier(false);
  @override
  final ValueNotifier<bool> carregando = ValueNotifier(false);
  @override
  final ValueNotifier<Duration> posicao =
      ValueNotifier(const Duration(seconds: 46));
  @override
  final ValueNotifier<Duration> duracao =
      ValueNotifier(const Duration(seconds: 119));
  @override
  final ValueNotifier<String?> erro = ValueNotifier(null);
  @override
  final ValueNotifier<bool> restritoPorIdade = ValueNotifier(false);
  @override
  final ValueNotifier<bool> verificacaoDeBot = ValueNotifier(false);

  int tentativasDeOutraVersao = 0;
  Future<bool> Function()? aoTentarOutraVersao;

  @override
  final ValueNotifier<Repetir> repetir = ValueNotifier(Repetir.nao);
  @override
  final ValueNotifier<double> velocidade = ValueNotifier(1);
  @override
  final ValueNotifier<DateTime?> dormirEm = ValueNotifier(null);
  @override
  final ValueNotifier<List<int>> qualidades =
      ValueNotifier(const [144, 360, 480, 720, 1080]);
  @override
  final ValueNotifier<int?> qualidadeAtual = ValueNotifier(720);
  @override
  final ValueNotifier<int> qualidadeEscolhida = ValueNotifier(0);
  @override
  Future<void> mudarQualidade(int altura) async {
    qualidadeEscolhida.value = altura;
    qualidadeAtual.value = alturaPara(qualidades.value, altura);
  }

  @override
  void embaralhar() => fila.value = [
        ...fila.value.take(1),
        ...fila.value.skip(1).toList().reversed,
      ];
  @override
  void mudarRepeticao(Repetir r) => repetir.value = r;
  @override
  Future<void> mudarVelocidade(double v) async => velocidade.value = v;
  @override
  void dormir(Duration? daquiA) =>
      dormirEm.value = daquiA == null ? null : DateTime.now().add(daquiA);

  @override
  Future<void> tocar(ItemVideo item, List<ItemVideo> fila, {Modo? modo}) async {
    this.fila.value = fila;
    if (modo != null) this.modo.value = modo;
    erro.value = null;
    restritoPorIdade.value = false;
    verificacaoDeBot.value = false;
    atual.value = item;
    tocando.value = true;
  }

  @override
  Future<bool> tentarOutraVersao() async {
    tentativasDeOutraVersao++;
    return aoTentarOutraVersao == null ? false : await aoTentarOutraVersao!();
  }

  @override
  void completarFila(List<ItemVideo> itens) {
    final ids = {for (final v in fila.value) v.id};
    fila.value = [
      ...fila.value,
      for (final v in itens)
        if (ids.add(v.id)) v
    ];
  }

  @override
  void mudarProximos(List<ItemVideo> itens) =>
      fila.value = filaCom(this, itens);

  @override
  void moverNaFila(int de, int para) => fila.value = filaMovida(this, de, para);
  @override
  void tocarASeguir(ItemVideo item) {}
  @override
  Future<void> trocarModo(Modo novo) async => modo.value = novo;
  @override
  Future<void> play() async => tocando.value = true;
  @override
  Future<void> pause() async => tocando.value = false;
  @override
  Future<void> seek(Duration position) async => posicao.value = position;
  @override
  Future<void> skipToNext() async {
    final p = proximos(this);
    if (p.isNotEmpty) atual.value = p.first;
  }

  @override
  Future<void> skipToPrevious() async {}
  @override
  Widget imagem() => const SizedBox.shrink();
}

/// Letras e ícones de verdade, para as fotos parecerem o app.
Future<void> carregarFontes() async {
  final onest = FontLoader('Onest')
    ..addFont(rootBundle.load('assets/fontes/Onest.ttf'));
  await onest.load();
  final icones = FontLoader('MaterialIcons')
    ..addFont(rootBundle.load('fonts/MaterialIcons-Regular.otf'));
  await icones.load();
}

class Bancada {
  Bancada(this.t, this.anno, this.catalogo, this.reprodutor);

  final WidgetTester t;
  final Anno anno;
  final CatalogoFalso catalogo;
  final ReprodutorFalso reprodutor;

  static Future<Bancada> montar(
    WidgetTester t, {
    Map<String, Object> guardado = const {},
    Size tela = const Size(390, 844),
    bool primeiraVez = false,
    void Function(CatalogoFalso c)? preparar,
  }) async {
    t.view.devicePixelRatio = 2;
    t.view.physicalSize = tela * 2;
    addTearDown(t.view.reset);
    // Girar a tela e esconder as barras: aqui não há Android para responder.
    t.binding.defaultBinaryMessenger
        .setMockMethodCallHandler(SystemChannels.platform, (_) async => null);
    Capa.imagem =
        (v, {required grande}) => _imagens[int.parse(v.id) % _imagens.length];
    SharedPreferences.setMockInitialValues({
      if (!primeiraVez)
        'categorias': ['musica', 'games', 'humor', 'vlogs', 'filmes'],
      ...guardado,
    });
    final p = await SharedPreferences.getInstance();
    final catalogo = CatalogoFalso();
    preparar?.call(catalogo);
    final reprodutor = ReprodutorFalso();
    final anno = Anno(
      ajustes: Ajustes(p),
      biblioteca: Biblioteca(p),
      catalogo: catalogo,
      reprodutor: reprodutor,
    );
    await t.pumpWidget(AnnoApp(anno));
    final b = Bancada(t, anno, catalogo, reprodutor);
    await b.assentar();
    return b;
  }

  /// Deixa as animações e as imagens terminarem.
  Future<void> assentar() async {
    for (var i = 0; i < 3; i++) {
      await t.pump(const Duration(milliseconds: 450));
      await t.runAsync(() async {
        for (final e in find.byType(Image).evaluate()) {
          final w = e.widget as Image;
          await precacheImage(w.image, e);
        }
      });
    }
    await t.pump(const Duration(milliseconds: 600));
  }

  Future<void> tocarEm(Finder f) async {
    await t.tap(f);
    await assentar();
  }

  /// Com as sombras de verdade. O teste costuma trocá-las por blocos.
  Future<void> foto(String nome) async {
    Future<void> sombras(bool reais) async {
      debugDisableShadows = !reais;
      void repintar(RenderObject o) {
        o.markNeedsPaint();
        o.visitChildren(repintar);
      }

      repintar(t.renderObject(find.byType(AnnoApp)));
      await t.pump();
    }

    await sombras(true);
    await expectLater(
        find.byType(AnnoApp), matchesGoldenFile('telas/$nome.png'));
    await sombras(false);
  }
}
