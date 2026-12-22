"""Referensstilar som sätts av pandoc (--citeproc) med en CSL-fil.

bibber.py äger datat och dess städning; den här modulen äger stilarna och
anropet. En ny stil är en CSL-fil här i katalogen och en rad i STYLES.
"""
import json
import os
import re
import shutil
import subprocess
import tempfile

HERE = os.path.dirname(os.path.abspath(__file__))

# Stilens namn (--style) -> CSL-fil. Stilen avgör språket: Chicago är engelsk.
STYLES = {"chicago": "chicago-author-date.csl"}

# CMOS 18, § 8.160: "Prepositions of five letters or more are now capitalized in
# the title of a work" (chicagomanualofstyle.org/help-tools/what-s-new.html).
# pandocs rubrikversal följer den äldre regeln och gör dem gemena.
_LONG_PREPOSITIONS = re.compile(
    r"\b(about|above|across|after|against|along|among|around|before|behind|below|"
    r"beneath|beside|besides|between|beyond|despite|during|except|inside|outside|"
    r"since|through|throughout|toward|towards|under|underneath|until|within|"
    r"without|versus)\b", re.IGNORECASE)


class CslError(Exception):
    """pandoc saknas eller kunde inte sätta referenserna."""


def available():
    return shutil.which("pandoc") is not None


def escape(text):
    """Avkodad text tillbaka till LaTeX, för fält som bibber räknat fram."""
    return re.sub(r"([&%$#_{}])", r"\\\1", text)


def headline(raw):
    """Förbereder en engelsk titel för pandocs rubrikversal.

    Långa prepositioner skyddas som versala. Det som redan står inom klamrar
    har författaren skyddat, och det lämnas som det är."""
    # pandoc läser ett rakt inledande ' som apostrof, så citatpar skrivs ut.
    # shortcut: 'the students' voice' sluter vid students', regeln byts om ett
    # bibliotek har en sådan titel. Accenten i \'e, ``…'', '90s och 'n' är inga citat.
    raw = re.sub(r"(?<![\w\\'`])'(?!\d|n')((?:[^'`]|\\'|(?<=\w)'(?=\w))+)(?<!\\)'(?![\w'])",
                 r"‘\1’", raw)
    out, depth = [], 0
    for part in re.split(r"([{}])", raw):
        depth += {"{": 1, "}": -1}.get(part, 0)
        out.append(part if depth else _LONG_PREPOSITIONS.sub(
            lambda m: "{" + m[0][0].upper() + m[0][1:] + "}", part))
    return "".join(out)


def _text(inlines):
    """pandocs inline-element som bibbers utdata: kursiv *…*, länkar som text."""
    out = []
    for el in inlines:
        kind, content = el["t"], el.get("c")
        if kind == "Str":
            out.append(content.replace("\u00a0", " "))
        elif kind in ("Space", "SoftBreak", "LineBreak"):
            out.append(" ")
        elif kind == "Emph":
            out.append(f"*{_text(content)}*")
        elif kind == "Quoted":
            left, right = "‘’" if content[0]["t"] == "SingleQuote" else "“”"
            out.append(left + _text(content[1]) + right)
        elif kind in ("Link", "Span"):
            out.append(_text(content[1]))
        elif kind in ("Code", "Math", "RawInline"):
            out.append(content[1])
        else:  # Strong, SmallCaps, Superscript …: bara innehållet
            out.append(_text(content))
    return "".join(out)


def _drop_bare_released(text, entry):
    """Stilen skriver "released" före programvarans datum ("Released May 3").
    Har datumet bara ett år står det redan efter författaren, och ordet blir
    ensamt kvar; CSL kan inte avgöra om datumet har en månad. En status som
    posten själv anger (pubstate) rörs inte."""
    if (entry.get("entrytype", "").lower() != "software" or entry.get("pubstate")
            or entry.get("month") or re.match(r"\s*-?\d{4}-\d", entry.get("date", ""))):
        return text
    head, sep, tail = text.rpartition("eleased.")
    return re.sub(r"[.,] [Rr]$", ".", head) + tail if sep and re.search(r"[.,] [Rr]$", head) else text


def render(entries, style):
    """Sätter posterna och ger {nyckel: referens} i stilens egen ordning.

    entries: {nyckel: fält}, där fälten är biblatex-källtext och entrytype är
    posttypen. Årssuffix (2024a) sätts av stilen, så en lista ska sättas i ett
    anrop.
    """
    if not entries:
        return {}
    # Löpnummer i stället för citekeys: en nyckel får innehålla tecken som
    # pandocs id:n inte bevarar.
    ids = {f"r{i}": key for i, key in enumerate(entries)}
    bib = ""
    for rid, key in ids.items():
        fields = "".join(f"  {f} = {{{v}}},\n" for f, v in entries[key].items()
                         if f != "entrytype" and v)
        bib += f"@{entries[key].get('entrytype', 'misc')}{{{rid},\n{fields}}}\n"
    with tempfile.TemporaryDirectory() as tmp:
        bib_path = os.path.join(tmp, "refs.bib")
        with open(bib_path, "w", encoding="utf-8") as f:
            f.write(bib)
        out = _pandoc(["-f", "markdown", "-t", "json", "--citeproc",
                       "--csl", os.path.join(HERE, STYLES[style]),
                       "--bibliography", bib_path], '---\nnocite: "@*"\n---\n')
    found = {}
    for block in json.loads(out)["blocks"]:
        for div in block["c"][1]:
            found[ids[div["c"][0][0].removeprefix("ref-")]] = " ".join(
                _text(b["c"]) for b in div["c"][1]).strip()
    found = {key: _drop_bare_released(text, entries[key]) for key, text in found.items()}
    missing = [key for key in entries if not found.get(key)]
    if missing:
        raise CslError("pandoc gave no reference for " + ", ".join(missing))
    return found


def _pandoc(args, text):
    try:
        r = subprocess.run(["pandoc", *args], input=text, capture_output=True,
                           encoding="utf-8", timeout=120, check=False)
    except (OSError, subprocess.TimeoutExpired) as e:
        raise CslError(str(e)) from e
    if r.returncode:
        raise CslError(r.stderr.strip())
    return r.stdout
