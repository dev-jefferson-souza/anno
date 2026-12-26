"""Conta quais músicas têm letra em cada fonte. Não mostra letra nenhuma."""
import json
import time
import urllib.error
import urllib.parse
import urllib.request

BR = """Matuê|Anos Luz
Raffa Moreira|Bro
Froid|Pseudosocial
Projota|Oh Meu Deus
Baco Exu do Blues|Te Amo Disgraça
Rincon Sapiência|Ponta de Lança
Djonga|Olho de Tigre
BK'|Quadros
Costa Gold|Dás Arábia
Racionais MC's|Negro Drama
Emicida|Passarinhos
Recayd Mob|Plaqtudum
Sidoka|Não me Sinto Mal Mais
Filipe Ret|Neurótico de Guerra
Haikaiss|Rap Lord
MC Kevinho|Olha a Explosão
Anitta|Vai Malandra
Charlie Brown Jr.|Só os Loucos Sabem
Legião Urbana|Tempo Perdido
Marília Mendonça|Infiel"""
FORA = """XXXTENTACION|Jocelyn Flores
Travis Scott|goosebumps
Lil Uzi Vert|XO TOUR Llif3
Migos|Bad and Boujee
Drake|Passionfruit
Kendrick Lamar|HUMBLE.
Lil Skies|Nowadays
Trippie Redd|Love Scars
21 Savage|Bank Account
Lil Pump|Gucci Gang
Ski Mask the Slump God|Take a Step Back
Lil Peep|Awful Things
Playboi Carti|Magnolia
Ed Sheeran|Shape of You
The Weeknd|Starboy
Dua Lipa|New Rules
Imagine Dragons|Believer
Twenty One Pilots|Heathens
Foo Fighters|Everlong
J Balvin|Mi Gente"""


def pegar(url):
    p = urllib.request.Request(url, headers={
        "User-Agent": "Anno (https://github.com/dev-jefferson-souza/anno)"})
    try:
        with urllib.request.urlopen(p, timeout=20) as r:
            return json.load(r)
    except urllib.error.HTTPError as e:
        return None if e.code == 404 else f"http {e.code}"
    except Exception as e:
        return type(e).__name__


q = urllib.parse.quote
for nome, lista in (("BR", BR), ("FORA", FORA)):
    n = {"lrclib": 0, "sincronizada": 0, "ovh": 0}
    for linha in lista.splitlines():
        artista, faixa = linha.split("|")
        r = pegar("https://lrclib.net/api/search?track_name="
                  f"{q(faixa)}&artist_name={q(artista)}")
        achou = isinstance(r, list)
        pura = achou and any(x.get("plainLyrics") for x in r)
        sinc = achou and any(x.get("syncedLyrics") for x in r)
        o = pegar(f"https://api.lyrics.ovh/v1/{q(artista)}/{q(faixa)}")
        ovh = isinstance(o, dict) and bool(o.get("lyrics", "").strip())
        n["lrclib"] += pura
        n["sincronizada"] += sinc
        n["ovh"] += ovh
        print("LINHA", nome, linha, "lrclib", pura, "sinc", sinc, "ovh",
              ovh, "" if achou else r, "" if ovh or o is None else str(o)[:40])
        time.sleep(.5)
    print("TOTAL", nome, len(lista.splitlines()), n)
