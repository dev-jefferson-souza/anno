# Anno

App pessoal em Flutter para ver só vídeos até o ano escolhido. O plano está em [PLAN.md](PLAN.md).

As pastas `android/` e `ios/` são geradas na compilação e ajustadas por `ferramentas/ajustar_android.py`.

O APK mais novo fica em **Releases**.

## Como contribuir

Nada vai direto para a `main`. Crie uma branch, abra um PR e espere o CI passar:

| Verificação | O que olha | Comando local |
|---|---|---|
| Formatação | estilo do código | `dart format lib test test_rede` |
| Lint | erros e más práticas, scripts e workflows | `flutter analyze` |
| Testes | regras e telas, com fotos | `flutter test --update-goldens` |
| Compila o Android | se o APK fecha | `flutter build apk` |

Ao juntar o PR na `main`, o APK sai sozinho em **Releases**.
