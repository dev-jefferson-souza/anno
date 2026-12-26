---
name: validar-antes-do-pr
description: Valida formatação, lint, testes e build do Anno no computador. Use sempre antes de criar ou atualizar um PR, e quando pedirem para conferir se está tudo passando.
---

# Validar antes do PR

1. Rode `python3 ferramentas/validar.py` na raiz. O build da primeira vez leva alguns minutos.
2. Se reprovar, corrija nesta ordem e rode tudo de novo:
   - Formatação: `dart format lib test test_rede`.
   - Lint: corrija a causa do aviso. `dart fix --apply` resolve os simples.
   - Testes: para um só, `flutter test test/arquivo_test.dart --name "nome"`.
   - Build: se o erro for na pasta `android/`, mude `ferramentas/`, nunca a pasta gerada.
3. Se mudou alguma tela, abra as fotos em `test/telas/` e confira.
4. Leia o resumo. Uma linha "Não rodou" precisa ir para a descrição do PR.
5. Com "Passou" no fim, siga `.agents/rules/entrega.md` para abrir o PR.
6. Depois de abrir, espere o GitHub Actions. Se ele reprovar algo que passou aqui, conte a diferença ao dono.
