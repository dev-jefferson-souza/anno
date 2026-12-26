---
trigger: always_on
description: O que é o Anno, onde fica cada coisa e as regras do código.
---

# O projeto

Anno é um app pessoal em Flutter, para Android, que mostra só vídeos do YouTube **até** um ano ou **só** de um ano. Sem conta, sem servidor e sem anúncios próprios. O dono é um só, fala português do Brasil e testa no próprio celular.

O pacote Dart se chama `videos`, e o identificador é `dev.jefferson.videos`. Não mude nenhum dos dois: trocar o identificador faz o app perder os dados e a atualização.

Leia o [README](../../README.md) para o desenho da arquitetura. O [PLAN.md](../../PLAN.md) é histórico: onde ele discordar do código, vale o código.

## Onde fica

| Quero mudar | Vá em |
|---|---|
| Cor, letra, medida, duração, curva | `lib/tema/tema.dart` |
| Tamanho geral da interface | `lib/tema/escala.dart` |
| Peça usada em mais de uma tela | `lib/componentes/` |
| Uma tela | `lib/telas/` |
| Ajustes, favoritos, histórico, playlists | `lib/estado/guardado.dart` |
| Lista com páginas | `lib/estado/listas.dart` (`ListaPaginada`) |
| Regra de "até" e "só" | `lib/dados/filtro_ano.dart` |
| Busca, canal, relacionados, comentários | `lib/dados/catalogo_youtube.dart` e os `leitor_de_*.dart` |
| Cache das buscas | `lib/dados/catalogo_guardado.dart` |
| Quem estava em alta em cada época | `lib/recomendar/em_alta.dart` |
| O que recomendar e em que ordem | `lib/recomendar/recomendador.dart` e `ordenar.dart` |
| Som, fila e notificação | `lib/player/tocador.dart` |
| Imagem do vídeo e qualidade | `lib/player/imagem.dart` |
| Manifesto, ícone e código Android | `ferramentas/` |
| Texto de "O que mudou" e versão | `lib/dados/novidades.dart` |

As telas falam com interfaces (`Catalogo`, `Reprodutor`, `FonteDeVideos`), nunca direto com o YouTube ou o player. Nos testes entram versões falsas, em `test/apoio.dart`.

## Não mexa sem o dono pedir

- `lib/dados/fonte_explode.dart` e `lib/dados/solucionador_quickjs.dart`. O acesso às faixas é mantido por ele.
- `lib/dados/descanso.dart`. Quando o YouTube recusa, o app para de pedir por um tempo. Não encurte, não contorne e não aumente a quantidade de pedidos.
- A assinatura do APK. A chave fica no secret `ANNO_CHAVE`. Nunca coloque keystore, senha ou token no repositório nem em log.

## Regras do código

- Nomes, comentários e textos da tela em português do Brasil. Comentário explica o porquê, não o que a linha faz.
- Nenhuma cor, tamanho de letra ou curva solta numa tela. Se o valor vale para mais de um lugar, ele vai para `lib/tema/`.
- Estado com `ChangeNotifier` e `ValueNotifier`. Não traga gerenciador de estado nem banco de dados.
- Dependência nova só com o acordo do dono.
- Mudou uma tela, confira os temas claro e escuro (preto puro) e os quatro tamanhos.
- O que surge entra com `Aparece` e tem saída. Item de lista anima só na primeira vez. Respeite "remover animações".
- Botão só com ícone precisa de `rotulo`, para o leitor de tela e para os testes.

## Desempenho e bateria

- JSON do YouTube tem centenas de KB. Leia fora da linha que desenha a tela, como `_pedir` faz em `catalogo_youtube.dart`. A função passada ao `Isolate.run` é solta e não pode usar `this`.
- `simples` e `fala`, em `ordenar.dart`, rodam milhares de vezes por lista e guardam o resultado. Não tire essa memória.
- Animação contínua usa `Ritmo` (30 quadros por segundo) e para quando o som pausa.
- Com a tela apagada ou em modo áudio, não baixe imagem de vídeo.

## Armadilhas

- `android/` é gerada e ignorada pelo git, em qualquer nível. Não edite nada lá: mude `ferramentas/ajustar_android.py` ou `ferramentas/nativo/`.
- Os testes não acessam a rede. `test_rede/` acessa o YouTube de verdade: não rode em laço nem coloque no CI dos PRs.
- `test/telas/` recebe as fotos das telas e não vai para o git. Olhe as fotos depois de mudar o visual.
- O YouTube só diz "há 9 anos". Isso é uma faixa entre 9 e 10, não uma data.
