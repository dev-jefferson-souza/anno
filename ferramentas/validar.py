"""Roda no computador o mesmo que o CI cobra num PR.

    python3 ferramentas/validar.py            tudo, obrigatório antes do PR
    python3 ferramentas/validar.py --rapido   sem compilar o APK
"""
import argparse
import hashlib
import shutil
import subprocess
import sys
import tempfile
from pathlib import Path

RAIZ = Path(__file__).resolve().parent.parent
RUFF = "ruff==0.14.5"
VERSAO_DO_FLUTTER = "3.50.4"

falhas = []
pulados = []


def rodar(*comando):
    print("$", *comando, flush=True)
    programa = shutil.which(comando[0])
    if programa is None:
        print(f"Não achei o programa: {comando[0]}")
        return False
    return subprocess.run([programa, *comando[1:]], cwd=RAIZ, check=False).returncode == 0


def etapa(nome, *comando):
    print(f"\n== {nome}", flush=True)
    if not rodar(*comando):
        falhas.append(nome)


def opcional(nome, programa, *comando):
    """Falta do programa não reprova, mas aparece no resumo."""
    if shutil.which(programa) is None:
        pulados.append(f"{nome} (falta instalar {programa})")
    else:
        etapa(nome, *comando)


def marca():
    """Muda quando algo que monta a pasta android/ muda."""
    h = hashlib.sha256(VERSAO_DO_FLUTTER.encode())
    arquivos = [RAIZ / "ferramentas/ajustar_android.py"]
    for pasta in ("nativo", "icone/res"):
        arquivos += (RAIZ / "ferramentas" / pasta).rglob("*")
    for a in sorted(arquivos):
        if a.is_file():
            h.update(a.relative_to(RAIZ).as_posix().encode())
            h.update(a.read_bytes())
    return h.hexdigest()


def preparar_android():
    """A pasta android/ é gerada. Refaz quando está velha."""
    destino = RAIZ / "android"
    selo = destino / ".anno"
    if selo.is_file() and selo.read_text() == marca():
        return True
    print("Gerando a pasta android/")
    with tempfile.TemporaryDirectory() as temporaria:
        base = Path(temporaria) / "base"
        if not rodar("flutter", "create", "--no-pub", "--platforms=android",
                     "--org", "dev.jefferson", "--project-name", "videos",
                     str(base)):
            return False
        if destino.exists():
            shutil.rmtree(destino)
        shutil.copytree(base / "android", destino)
    ajuste = subprocess.run(
        [sys.executable, "ferramentas/ajustar_android.py"], cwd=RAIZ,
        check=False)
    if ajuste.returncode != 0:
        return False
    selo.write_text(marca())
    return True


def main():
    opcoes = argparse.ArgumentParser(description="Valida antes do PR.")
    opcoes.add_argument("--rapido", action="store_true",
                        help="não compila o APK (não vale para abrir PR)")
    rapido = opcoes.parse_args().rapido

    etapa("Dependências", "flutter", "pub", "get")
    if falhas:
        return 1
    etapa("Formatação", "dart", "format", "--output=none",
          "--set-exit-if-changed", "lib", "test", "test_rede")
    etapa("Lint", "flutter", "analyze", "--fatal-infos", "--fatal-warnings")
    opcional("Lint dos scripts", "pipx",
             "pipx", "run", RUFF, "check", "ferramentas")
    opcional("Lint dos workflows", "actionlint", "actionlint")
    etapa("Testes", "flutter", "test", "--update-goldens")
    if rapido:
        pulados.append("Build (--rapido)")
    else:
        print("\n== Build", flush=True)
        if not (preparar_android() and rodar(
                "flutter", "build", "apk", "--release",
                "--target-platform", "android-arm64")):
            falhas.append("Build")

    print("\n== Resumo")
    for p in pulados:
        print("Não rodou:", p)
    for f in falhas:
        print("REPROVADO:", f)
    if falhas:
        return 1
    if rapido:
        print("Passou, mas sem o build. Rode sem --rapido antes do PR.")
    else:
        print("Passou.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
