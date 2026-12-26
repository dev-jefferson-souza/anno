# Plano: app de vídeos até o ano escolhido

Nome do app: **Anno** (provisório). Identificador interno: `dev.jefferson.videos`, não muda.

App pessoal em Flutter, para Android (APK) e iPhone (IPA via SideStore), que mostra só vídeos até um ano, ou só de um ano. Sem login, sem servidor, sem anúncios próprios e sem custo. Não será publicado em loja.

**Situação:** Fases 0 a 4 escritas. Falta o dono testar no celular e a Fase 5 (iPhone).

**Mudanças em relação ao plano abaixo**

- A extração das faixas (`fonte_explode.dart` e `solucionador_quickjs.dart`) é mantida pelo dono do projeto.
- Busca, relacionados, canal e comentários ficam em `catalogo_youtube.dart`, atrás da interface `Catalogo`.
- Sem Riverpod e sem Drift: `ChangeNotifier` e `shared_preferences` bastam.
- A busca confia nas datas de `before:` e `after:` e não abre mais vídeo por vídeo.
- O som é sempre a base do player. A imagem entra por cima, em baixa, e sobe sozinha até 720p. A pessoa pode fixar até 1080p.
- As recomendações saem de `lib/recomendar/`. Para mudar quem está em alta em cada época, edite `em_alta.dart`.
- Para conferir as recomendações com o YouTube de verdade, rode **Actions > Amostra das recomendações**.

## Como trabalhar neste plano

- Tudo é feito pelo Opus, em sequência. Faça **uma fase por vez** e pare no portão de cada uma. Só o dono do projeto pode testar no celular.
- **Não avance da Fase 1** sem o "funcionou" dele. Ela contém o maior risco.
- O protótipo aprovado manda no visual: https://claude.ai/artifact/6NjrjVY5HZCSafYHBXEArW. Copie `Main.dc.html` para `docs/prototipo/` no primeiro commit.
- Antes de fixar versões, confira no pub.dev. As versões abaixo vêm de páginas vistas em outubro de 2026.
- Nenhuma cor, tamanho, raio ou duração solta em tela. Tudo vem de `lib/tema/`.
- Textos em português do Brasil.
- Se algo do YouTube falhar, mostre o erro real na tela e um botão de copiar o erro.

## Decisões técnicas

| Parte | Escolha | Observação |
|---|---|---|
| App | Flutter estável | Um código para os dois celulares |
| Dados do YouTube | `youtube_explode_dart` 3.1.0 | Licença BSD. Tem busca, relacionados, comentários e faixas só de áudio |
| Player | `media_kit` 1.2.6 + `media_kit_video` | Aceita faixa de áudio externa (`AudioTrack.uri`) e cabeçalhos HTTP |
| Segundo plano | `audio_service` 0.18.19 | Notificação e tela de bloqueio |
| Estado | `flutter_riverpod` | |
| Dados locais | `drift` (SQLite) + `shared_preferences` | Favoritos, histórico, datas em cache / ajustes |
| Fonte | Onest, embutida em `assets/` | Não baixar em tempo de execução |

**Por que faixas separadas:** os arquivos do YouTube com vídeo e áudio juntos só vão até 360p. Para 720p, abra a faixa só de vídeo e anexe a de áudio com `AudioTrack.uri`.

**Isolamento:** todo acesso ao YouTube passa por uma interface `FonteDeVideos` (`buscar`, `relacionados`, `comentarios`, `faixas`, `canal`, `dataExata`). Nenhuma tela importa `youtube_explode_dart`. Assim dá para trocar a extração sem mexer no resto.

## Estrutura

```
lib/
  tema/        cores, tipografia, medidas, movimento, escala
  componentes/ botão, badge, cartão, linha de vídeo, folha, dock, Aparece
  dados/       fonte_de_videos.dart, fonte_explode.dart, banco/, filtro_ano.dart
  player/      controlador, integração com audio_service
  telas/       inicio, busca, favoritos, canal, player, ajustes
.github/workflows/ android.yml, ios.yml
docs/prototipo/
```

## Fase 0: repositório e APK automático

1. Criar o projeto Flutter e o `android.yml`: roda `flutter analyze`, `flutter test` e `flutter build apk --release`, e publica o APK numa Release do GitHub, para baixar pelo celular.
2. Assinar sempre com a **mesma chave**, guardada nos Secrets do repositório. Sem isso, cada atualização exige desinstalar o app. Nunca commitar a chave.

**Portão 0:** o APK abre no celular do dono.

## Fase 1: teste do que é arriscado (sem visual)

Uma tela simples com campo de busca, ano e lista.

1. Buscar um termo com `before:AAAA-01-01` do ano seguinte e listar os resultados.
2. Tocar a faixa **só de áudio**, em streaming.
3. Continuar tocando com a **tela apagada** por pelo menos 10 minutos, com controles na notificação.
4. Tocar vídeo em 720p com áudio externo e alternar Vídeo/Áudio mantendo a posição.

Android: permissões `WAKE_LOCK`, `FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK` e a de notificações, além do serviço e do receiver que o `audio_service` pede.

**Risco conhecido:** alguns clientes do YouTube exigem resolver um desafio em JavaScript, e a solução pronta da biblioteca usa Deno, que não roda no celular. Tente nesta ordem:

1. Clientes que entregam a faixa sem o desafio.
2. Um solucionador próprio com um motor JS embutido, como QuickJS.
3. No Android, o NewPipe Extractor por canal nativo. É GPLv3 e não atende o iPhone, então avise o dono antes de adotar.

**Portão 1:** o dono testa 10 vídeos variados, incluindo clipes de música. Pelo menos 9 devem tocar, e o áudio deve resistir à tela apagada. Se não passar, pare e replaneje.

## Fase 2: base visual

1. **Cores**

| Token | Escuro (AMOLED) | Claro |
|---|---|---|
| fundo | `#000000` | `#F6F6F7` |
| texto | `#F7F7F8` | `#111113` |
| texto secundário | `#A5A5AB` | `#5D5D64` |
| badge | `#2A2A2E` | `#E7E7EA` |
| superfície elevada | `#1A1A1D` | `#FFFFFF` |
| vermelho (ação) | `#E3142A` | `#D90F25` |
| vermelho (texto e ícone) | `#FF4A57` | `#C80D21` |

2. **Escala:** Mínimo 0,8, Menor 0,9, Padrão 1,0 e Maior 1,1. Multiplica todas as medidas e textos a partir de um só lugar. A área de toque nunca fica abaixo de 44, mesmo com o desenho menor. Respeitar também o tamanho de fonte do sistema.
3. **Movimento:** componente único `Aparece`. Entrada: 460 ms, sobe 20 e surge, com 50 ms entre itens, até 6. Saída: 180 ms, desce 10 e some. Botões encolhem para 0,95 e voltam com mola.
4. **Listas:** cada item anima só na primeira vez que aparece, e não anima ao sair pela borda.
5. Com "remover animações" ativo no sistema, nada se move.

**Portão 2:** uma tela de amostra com todos os componentes, nos dois temas e nos quatro tamanhos.

## Fase 3: telas

- **Início:** título com o ano, badges de categoria com rolagem lateral, destaque, "Para ouvir" e listas.
- **Categorias:** Música, Games, Humor, Vlogs, Filmes e séries, Animação, Esportes, Tecnologia, Ciência, Documentários, Culinária, Viagem, Carros, Faça você mesmo e Aulas. "Tudo" vem sempre primeiro. O botão + abre o painel para ligar, desligar, reordenar e **criar categorias próprias** a partir de um termo de busca, como "rap nacional". As nove primeiras, até Ciência, vêm ligadas. Ficam em um só arquivo, cada uma com nome e termos de busca.
- **Painel do ano:** 2005 até o ano atual, "Até esse ano" ou "Só esse ano".
- **Dock:** reprodutor flutuante com a cor da capa e, separado, o menu em pílula.
- **Player:** vídeo **fixo no topo**; abas "A seguir" e "Comentários"; só a lista rola; título, controles e progresso fixos embaixo; seletor Vídeo/Áudio pequeno, entre os tempos. No áudio, a capa encolhe ao rolar.
- **Busca:** sugestões, buscas recentes e filtros.
- **Canal:** vídeos do canal dentro do período.
- **Favoritos:** favoritos e histórico, salvos no celular.
- **Ajustes:** tamanho dos elementos, abrir por padrão em, tema, qualidade.

**Abrir por padrão em:** Vídeo, Automático ou Áudio. Automático abre música em áudio e o resto em vídeo, e vem marcado. Vale ao abrir algo de uma lista. Se a pessoa trocar o modo no player, a troca vale para o resto da fila, sem mudar o ajuste.

**Portão 3:** o dono compara com o protótipo.

## Fase 4: filtro, recomendações e comentários

**Filtro de ano (função pura, com testes)**

- "Até 2017" inclui 31/12/2017. "Só 2017" vai de 01/01 a 31/12.
- A busca leva `before:` e `after:`, e o resultado passa pelo filtro de novo.
- Data relativa ("há 9 anos") só decide quando está longe da virada. Na dúvida, buscar a data exata antes de mostrar e guardar no banco.
- Item sem data confirmada não aparece.

**Recomendações:** relacionados dos últimos assistidos e dos favoritos, mais buscas por categoria. Remover repetidos, o que já foi visto há pouco e o que passa do ano. No primeiro uso, perguntar os gostos.

**A seguir:** o primeiro da lista é sempre o que toca depois.

**Comentários:** só leitura, filtrados pelo período. Carregar por páginas, com limite, e dizer quando não achar mais. Botão "Abrir no YouTube" para responder.

**Dados móveis:** só áudio usa a faixa de áudio. Se ela não existir, usar vídeo em 144p. Buffer curto, sem baixar o arquivo inteiro.

**Portão 4:** uma semana de uso normal.

## Fase 5: iPhone

1. `ios.yml` em runner macOS: `flutter build ios --release --no-codesign` e empacotar o `.app` como IPA sem assinatura.
2. `UIBackgroundModes` com `audio` no `Info.plist`.
3. Instalar pelo SideStore. Precisa de um computador só na primeira vez, e de renovar a cada 7 dias.

**Portão 5:** toca com a tela bloqueada no iPhone.

## Fora do escopo

Login, responder comentários, downloads, publicação em lojas, anúncios e qualquer reprodução escondida.
