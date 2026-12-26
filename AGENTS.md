# Anno: instruções para ferramentas de IA

Leia antes de mexer em qualquer coisa:

1. [.agents/rules/projeto.md](.agents/rules/projeto.md): como o app é montado e as regras do código.
2. [.agents/rules/entrega.md](.agents/rules/entrega.md): como validar, commitar e abrir PR.

**Antes de criar ou atualizar um PR**, valide build, testes, formatação e lint no computador:

```sh
python3 ferramentas/validar.py
```

Só abra o PR se o resumo terminar em "Passou". O GitHub Actions é a segunda barreira, não a primeira.
