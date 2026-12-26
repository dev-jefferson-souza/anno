"""Gera os ícones do Android a partir do desenho. Precisa do rsvg-convert.

Uso: python3 ferramentas/icone/gerar.py
"""

import pathlib
import subprocess

AQUI = pathlib.Path(__file__).parent
FUNDO, CLARO, VERMELHO = "#0A0A0C", "#F7F7F8", "#FF3B49"
DENSIDADES = {"mdpi": 1, "hdpi": 1.5, "xhdpi": 2, "xxhdpi": 3, "xxxhdpi": 4}


def marca(claro: str, vermelho: str) -> str:
    """O "a": a volta do ano e a barra onde ele para. Quadro de 512."""
    return f"""
    <mask id="corte" maskUnits="userSpaceOnUse" x="0" y="0"
      width="512" height="512"><path fill="#fff" d="M0 0h512v512H0z"/>
      <rect x="306" y="0" width="206" height="512" fill="#000"/></mask>
    <g transform="translate(256 256) scale(1.16) translate(-249 -256)">
      <circle cx="232" cy="256" r="88" fill="none" stroke="{claro}"
        stroke-width="52" mask="url(#corte)"/>
      <rect x="316" y="142" width="52" height="228" rx="26" fill="{vermelho}"/>
    </g>"""


def svg(dentro: str, quadro: str = "0 0 512 512") -> str:
    return (
        f'<svg xmlns="http://www.w3.org/2000/svg" viewBox="{quadro}">{dentro}</svg>'
    )


def salvar(desenho: str, destino: pathlib.Path, lado: float) -> None:
    destino.parent.mkdir(parents=True, exist_ok=True)
    subprocess.run(
        ["rsvg-convert", "-w", str(round(lado)), "-o", str(destino)],
        input=desenho.encode(),
        check=True,
    )


redonda = svg(
    f'<circle cx="256" cy="256" r="256" fill="{FUNDO}"/>' + marca(CLARO, VERMELHO)
)
# O Android mostra só os 72 dp do meio, de 108. O resto é sobra para o corte.
SOBRA = "-128 -128 768 768"
# Na barra de avisos só conta a forma, então ela ocupa o quadro quase todo.
JUSTO = "88 88 336 336"

(AQUI / "anno.svg").write_text(redonda + "\n")
for nome, fator in DENSIDADES.items():
    mipmap = AQUI / "res" / f"mipmap-{nome}"
    salvar(redonda, mipmap / "ic_launcher.png", 48 * fator)
    salvar(svg(marca(CLARO, VERMELHO), SOBRA), mipmap / "ic_frente.png", 108 * fator)
    salvar(svg(marca("#fff", "#fff"), SOBRA), mipmap / "ic_mono.png", 108 * fator)
    salvar(
        svg(marca("#fff", "#fff"), JUSTO),
        AQUI / "res" / f"drawable-{nome}" / "ic_notificacao.png",
        24 * fator,
    )
