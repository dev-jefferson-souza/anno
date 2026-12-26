---
trigger: always_on
description: Validação obrigatória antes do PR, commits, branches e versão.
---

# Entrega

## Antes de criar ou atualizar um PR

Rode na raiz do projeto:

```sh
python3 ferramentas/validar.py
```

| Etapa | Comando que ele roda |
|---|---|
| Formatação | `dart format --output=none --set-exit-if-changed lib test test_rede` |
| Lint | `flutter analyze --fatal-infos --fatal-warnings` |
| Lint de scripts e workflows | `ruff` e `actionlint`, se instalados |
| Testes | `flutter test --update-goldens` |
| Build | `flutter build apk --release --target-platform android-arm64` |

- **Só abra o PR se o resumo terminar em "Passou".** O GitHub Actions é a segunda barreira. Não use o CI para descobrir erro que daria para ver aqui.
- Faça o build mesmo quando a mudança é só em Dart. O CI pula o build nesse caso, então esta é a única conferência antes da `main`.
- `--rapido` pula o build. Serve durante o trabalho, não para abrir PR.
- Mudou algo depois de validar? Valide de novo.
- Reprovou? Corrija a causa. Não apague teste, não afrouxe `analysis_options.yaml` e não use `// ignore` só para passar.
- Não dá para rodar neste ambiente (sem Flutter ou sem o SDK do Android)? Diga isso ao dono e escreva no PR o que não foi validado. Nunca diga que passou sem ter rodado.

É preciso ter Flutter 3.50.4, Java 17, o SDK do Android e Python 3.

## Branch, commit e PR

- Nunca envie direto para a `main`. Crie uma branch com o tipo na frente, como `feat/mais-vistos`, e abra um PR.
- Só o dono autoriza juntar. Juntar na `main` publica um APK em Releases.
- Junte com merge normal, sem squash, para manter os commits separados.
- Use a identidade do git já configurada. Não troque nome nem e-mail do autor.
- Mensagem e descrição em português, dizendo o que muda para quem usa. No PR, conte também como validou e o que só dá para conferir no celular.
- Mudança de comportamento vem com teste. Correção de bug vem com um teste que falhava antes.

### Commits semânticos

Formato: `tipo: o que muda`, em português e com o tipo em minúsculas. Exemplo: `fix: "Para ouvir" não anda mais sozinha ao voltar ao topo`.

| Tipo | Quando usar | Tag do PR |
|---|---|---|
| `feat` | Função nova para quem usa | `[FEAT]` |
| `improvement` | Melhora algo que já existe | `[IMPROVEMENT]` |
| `fix` | Corrige um erro | `[FIX]` |
| `perf` | Mais rápido, menos bateria ou menos dados | `[PERF]` |
| `refactor` | Muda o código sem mudar o comportamento | `[REFACTOR]` |
| `styles` | Formatação e lint | `[STYLES]` |
| `test` | Só testes | `[TEST]` |
| `docs` | README, plano e instruções para IA | `[DOCS]` |
| `ci` | GitHub Actions | `[CI]` |
| `chore` | Dependências, versão e outras tarefas | `[CHORE]` |

- Um commit por funcionalidade ou correção, já com os testes dela. Não junte duas coisas no mesmo commit.
- Ajustes de formatação e lint vão juntos no último commit do PR, como `styles`.
- O nome do PR começa com a tag: `[FEAT] Mais vistos dentro das categorias`. Se o PR tem mais de um tipo, use o da mudança principal.
- Não reescreva commits que já foram enviados só para encaixar no padrão.

## Versão

Quando a mudança aparece para quem usa, acrescente uma linha em `lib/dados/novidades.dart`. Versão nova muda em dois lugares, que precisam bater: `versaoDoApp`, nesse arquivo, e `version`, no `pubspec.yaml`. Se mudou o que o app faz, atualize também o README.
