<img src="ferramentas/icone/anno.svg" width="96" alt="Logo do Anno, a letra a com uma barra vermelha">

# Anno

O YouTube até o ano que você escolher. Marque **Até 2017** e a busca, o Início, as recomendações e os comentários param ali.

App pessoal em Flutter, para Android, com iPhone nos planos. Sem conta, sem servidor e sem anúncios próprios. Não tem vínculo com o YouTube nem com o Google.

<p>
  <img src="docs/telas/inicio.png" width="200" alt="Início, com o ano no topo, categorias e um vídeo em destaque">
  <img src="docs/telas/player-audio.png" width="200" alt="Player de áudio, com as capas da fila lado a lado">
  <img src="docs/telas/player-video.png" width="200" alt="Player de vídeo, com escolha de qualidade">
  <img src="docs/telas/tema-claro.png" width="200" alt="Player no tema claro">
</p>

<sub>As capas das imagens são ilustrações geradas para os testes.</sub>

## O que ele faz

**Descobrir**

- Período em qualquer ano desde 2005: "até" ou "só esse ano".
- Recomendações de quem estava em alta em cada época, por gênero, ajustadas ao que você ouve e favorita.
- Filtro de origem no Início e em "A seguir": tudo, só do Brasil ou em inglês.
- Recomendações ajustáveis: mais ou menos de cada gênero, artista ou canal, e um botão para recomeçar do zero.
- Dentro da categoria, ordem por recomendação ou pelos mais vistos.
- Quinze categorias, mais as que você criar. Segure e arraste para mudar a ordem.
- Busca com sugestões, filtros e histórico, e a página de cada canal dentro do período.
- Comentários da época, só leitura, com respostas e em tela cheia.

**Ouvir e ver**

- Modo áudio, que baixa só o som, e modo vídeo até 1080p.
- O vídeo entra direto na qualidade certa para a internet, e trocar de qualidade não para a imagem.
- No modo áudio, pula conversa e silêncio dos clipes, quando alguém já marcou o trecho no SponsorBlock. Dá para desligar.
- Toca com a tela apagada, com controles na notificação.
- Toque duplo no vídeo adianta ou volta 10 segundos, e toques seguidos somam.
- Fila que dá para arrastar e abrir em tela cheia, repetir, embaralhar, velocidade, timer para dormir e tela cheia.

**Guardar**

- Playlists, favoritos e histórico, tudo no aparelho.
- Compartilhar o link de qualquer vídeo.

**Aparência**

- Tema claro e escuro (AMOLED), quatro tamanhos de elementos e respeito a "remover animações" do sistema.

## Como instalar

Baixe o `.apk` mais novo em [Releases](../../releases) e abra no Android (64 bits). Para atualizar por cima, sem desinstalar, os APKs precisam sair com a mesma assinatura: ela fica no secret `ANNO_CHAVE` (um keystore em base64). O iPhone ainda não tem versão.

## Arquitetura

As telas não conhecem o YouTube nem o player. Elas falam com interfaces, e o que está por trás pode ser trocado, inclusive por versões falsas nos testes.

```mermaid
flowchart TD
  T["telas/ e componentes/"] --> E["estado/<br>Anno, Ajustes, Biblioteca, listas"]
  E --> R["recomendar/<br>Recomendador"]
  E --> P(["Reprodutor"])
  E --> S[("Aparelho<br>shared_preferences")]
  R --> C(["Catalogo"])
  T --> C
  C -. guarda por dias .-> CG["CatalogoGuardado"]
  CG --> CY["CatalogoYoutube<br>busca, canal, comentários"]
  P -. implementa .-> TO["Tocador<br>som, fila, notificação"]
  TO --> I["Imagem<br>vídeo mudo em camadas"]
  TO --> F(["FonteDeVideos"])
  F -. implementa .-> FE["FonteExplode<br>endereços de som e vídeo"]
```

Os nomes em caixa arredondada são interfaces.

| Pasta | O que tem |
|---|---|
| `lib/tema` | Cores, medidas, letras, movimento e a escala geral. Mudou aqui, mudou no app todo |
| `lib/componentes` | Peças reaproveitadas, como etiquetas, linhas de vídeo, dock, folhas e animações |
| `lib/telas` | Início, busca, sua lista, playlists, canal, player e ajustes |
| `lib/estado` | O que muda enquanto o app roda e o que fica salvo |
| `lib/dados` | Modelos, regras de período e conversa com o YouTube |
| `lib/recomendar` | Quem estava em alta (`em_alta.dart`), notas e ordem |
| `lib/player` | Som, imagem e notificação |
| `ferramentas` | Validação antes do PR, ajustes da pasta `android/`, que é gerada na compilação, o código nativo e o ícone |
| `test` | Regras e telas, com fotos |
| `test_rede` | Consulta o YouTube de verdade, sob demanda |

### Decisões que valem saber

- **O som manda.** Ele toca num player próprio, e o vídeo é uma camada muda que o acompanha com ajustes mínimos de velocidade. Para trocar a qualidade, a camada nova carrega escondida e só então cobre a antiga.
- **Data aproximada é tratada como faixa.** "Há 9 anos" quer dizer entre 9 e 10. O filtro só decide sozinho quando a faixa inteira cai de um lado.
- **A escala é uma só.** O app é montado numa tela maior ou menor e ajustado ao aparelho, como mudar a base do `rem` no CSS. Nenhuma tela sabe em que tamanho está.
- **Animação de entrada só na primeira vez.** Rolar de volta não repete.
- **Sem gerenciador de estado externo.** `ChangeNotifier` e `ValueNotifier` dão conta.

## Desenvolvimento

Flutter 3.50.4. A pasta `android/` não fica no repositório:

```sh
flutter create --no-pub --platforms=android --org dev.jefferson --project-name videos /tmp/base
cp -r /tmp/base/android android
python3 ferramentas/ajustar_android.py
flutter run
```

Nada vai direto para a `main`. Crie uma branch, rode `python3 ferramentas/validar.py`, que confere tudo abaixo, e só então abra o PR. O CI confere de novo:

| Verificação | O que olha | Comando local |
|---|---|---|
| Formatação | Estilo do código | `dart format lib test test_rede` |
| Lint | Erros e más práticas, scripts e workflows | `flutter analyze` |
| Testes | Regras e telas | `flutter test --update-goldens` |
| Compila o Android | Se o APK fecha, só quando muda dependência, recurso ou configuração | `flutter build apk` |

Ao juntar na `main`, o APK sai sozinho em **Releases**. O plano e o que falta estão em [PLAN.md](PLAN.md). As instruções para ferramentas de IA ficam em [AGENTS.md](AGENTS.md) e na pasta `.agents`.

## Limites conhecidos

- Muitas buscas seguidas fazem o YouTube barrar o aparelho por um tempo. O app faz poucas por vez, guarda os resultados e, se for barrado, espera antes de tentar de novo.
- Quando o YouTube muda algo, a reprodução ou a busca pode parar até o app ser atualizado.
- O YouTube só informa o ano aproximado dos comentários, então alguns podem ser do ano seguinte.
- Favoritos e playlists ficam só no aparelho. Desinstalar apaga tudo.

## Créditos

Fonte [Onest](assets/fontes/OFL.txt), sob a SIL Open Font License. Reprodução com [media_kit](https://github.com/media-kit/media-kit) e [audio_service](https://github.com/ryanheise/audio_service). Dados com [youtube_explode_dart](https://github.com/Hexer10/youtube_explode_dart). Trechos sem música do [SponsorBlock](https://sponsor.ajay.app), com dados sob [CC BY-NC-SA 4.0](https://creativecommons.org/licenses/by-nc-sa/4.0/).
