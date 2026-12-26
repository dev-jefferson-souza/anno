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

- Nunca envie direto para a `main`. Crie uma branch como `feat/...`, `fix/...` ou `perf/...` e abra um PR.
- Só o dono autoriza juntar. Juntar na `main` publica um APK em Releases.
- Use a identidade do git já configurada. Não troque nome nem e-mail do autor.
- Mensagem e descrição em português, dizendo o que muda para quem usa. No PR, conte também como validou e o que só dá para conferir no celular.
- Mudança de comportamento vem com teste. Correção de bug vem com um teste que falhava antes.

## Versão

Quando a mudança aparece para quem usa, acrescente uma linha em `lib/dados/novidades.dart`. Versão nova muda em dois lugares, que precisam bater: `versaoDoApp`, nesse arquivo, e `version`, no `pubspec.yaml`. Se mudou o que o app faz, atualize também o README.
