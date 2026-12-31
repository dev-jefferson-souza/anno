/// Versão do app e histórico do que entrou em cada atualização.
const versaoDoApp = '0.4.3';

/// Número do build vindo do GitHub Actions (`--dart-define=ANNO_BUILD=...`).
const _buildDoApp = String.fromEnvironment('ANNO_BUILD');

/// Texto exibido em Ajustes e na tela de novidades.
String get rotuloDaVersao => _buildDoApp.isEmpty
    ? 'Versão $versaoDoApp'
    : 'Versão $versaoDoApp (build $_buildDoApp)';

class NotaDeVersao {
  const NotaDeVersao({
    required this.versao,
    required this.data,
    required this.mudancas,
  });

  final String versao;
  final String data;
  final List<String> mudancas;
}

/// Do mais novo para o mais antigo.
const historicoDeVersoes = <NotaDeVersao>[
  NotaDeVersao(
    versao: '0.4.3',
    data: 'Dezembro 2026',
    mudancas: [
      'O diagnóstico agora mostra por que o app fechou sozinho.',
    ],
  ),
  NotaDeVersao(
    versao: '0.4.2',
    data: 'Dezembro 2026',
    mudancas: [
      'Menos pedidos ao YouTube ao abrir o app e aviso claro quando a rede pede verificação.',
      '"Não quero ver isso" tira o vídeo na hora, com opção de desfazer.',
    ],
  ),
  NotaDeVersao(
    versao: '0.4.1',
    data: 'Dezembro 2026',
    mudancas: [
      'A fila continua se completando sozinha mesmo com o player fechado ou a tela apagada.',
      'Vídeos restritos por idade não travam mais a fila: em música, tenta outra versão e avança sozinho.',
      'Puxar o Início para atualizar agora traz outros vídeos.',
      'Em A seguir, segure e arraste para mudar a ordem.',
      'A seguir também abre em tela cheia.',
      'A seguir mostra a fila inteira e continua carregando.',
      'De áudio para vídeo, a imagem entra direto na qualidade automática.',
    ],
  ),
  NotaDeVersao(
    versao: '0.4.0',
    data: 'Dezembro 2026',
    mudancas: [
      'Dentro de cada categoria, escolha entre Recomendados e Mais vistos.',
      'Ícone novo.',
      'Comentários em tela cheia, com curtidas, fotos e respostas.',
      'Rolagem mais lisa enquanto o app busca vídeos.',
      'Gasta menos bateria com o som pausado e com o player de áudio aberto.',
    ],
  ),
  NotaDeVersao(
    versao: '0.3.0',
    data: 'Dezembro 2026',
    mudancas: [
      'Buscas agora usam a API JSON do YouTube com sessão única, reduzindo drasticamente bloqueios e pausas.',
      'Início mais leve: cada seção resumida faz menos buscas por vez e pré-carrega menos fora da tela.',
      'Paginação reaproveita o token da página seguinte sem refazer a página 1.',
      'Canais e vídeos relacionados também ficam em cache, com deduplicação de pedidos repetidos.',
      'Mais canais brasileiros cadastrados e menos consultas de país por rodada.',
      'Versão do app e histórico de novidades visíveis direto em Ajustes.',
    ],
  ),
  NotaDeVersao(
    versao: '0.2.0',
    data: 'Dezembro 2026',
    mudancas: [
      'Listas não encerram cedo quando uma leva vem vazia ou quando o YouTube pede pausa.',
      'Filtro por origem (Tudo, Brasil e Em inglês) e ajuste fino de gosto.',
      'Playlists locais, categorias reorganizáveis por arraste e tema claro.',
      'Tela cheia completa, toque duplo para adiantar/voltar 10 s e opção de pular trechos sem música (SponsorBlock).',
      'Troca de qualidade sem pausar o vídeo e compartilhamento pelo menu de opções.',
    ],
  ),
  NotaDeVersao(
    versao: '0.1.0',
    data: 'Dezembro 2026',
    mudancas: [
      'Primeira versão do Anno: vídeos até o ano escolhido ou só de um ano.',
      'Reprodução em áudio ou vídeo até 720p/1080p, com segundo plano e controles na notificação.',
      'Motor QuickJS embutido e múltiplos clientes do YouTube para evitar erros 403.',
    ],
  ),
];
