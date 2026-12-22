#!/usr/bin/env python3
import argparse
import collections
import collections.abc
import dataclasses
import hashlib
import json
import os
import re
import subprocess
import sys
import time
import unicodedata

import bibtexparser
from bibtexparser.middlewares.names import parse_single_name_into_parts
from fuzzywuzzy import fuzz
from pylatexenc.latex2text import LatexNodes2Text

import bibber_csl

# Lazy imports för interaktivt läge (prompt_toolkit är tungt)
_interactive_imports_done = False


def _ensure_interactive_imports():
    """Importerar tunga bibliotek för interaktivt läge vid behov."""
    global _interactive_imports_done
    if _interactive_imports_done:
        return

    global pyperclip, PromptSession, Application, get_app
    global StyleAndTextTuples, FileHistory, KeyBindings, Layout
    global Float, FloatContainer, Window, FormattedTextControl
    global ScrollbarMargin, Dialog, Frame, TextArea

    import pyperclip as _pyperclip
    pyperclip = _pyperclip

    from prompt_toolkit import PromptSession as _PromptSession
    from prompt_toolkit.application import Application as _Application
    from prompt_toolkit.application.current import get_app as _get_app
    from prompt_toolkit.formatted_text import StyleAndTextTuples as _StyleAndTextTuples
    from prompt_toolkit.history import FileHistory as _FileHistory
    from prompt_toolkit.key_binding import KeyBindings as _KeyBindings
    from prompt_toolkit.layout import Layout as _Layout
    from prompt_toolkit.layout.containers import Float as _Float
    from prompt_toolkit.layout.containers import FloatContainer as _FloatContainer
    from prompt_toolkit.layout.containers import Window as _Window
    from prompt_toolkit.layout.controls import (
        FormattedTextControl as _FormattedTextControl,
    )
    from prompt_toolkit.layout.margins import ScrollbarMargin as _ScrollbarMargin
    from prompt_toolkit.widgets import Dialog as _Dialog
    from prompt_toolkit.widgets import Frame as _Frame
    from prompt_toolkit.widgets import TextArea as _TextArea

    PromptSession = _PromptSession
    Application = _Application
    get_app = _get_app
    StyleAndTextTuples = _StyleAndTextTuples
    FileHistory = _FileHistory
    KeyBindings = _KeyBindings
    Layout = _Layout
    Float = _Float
    FloatContainer = _FloatContainer
    Window = _Window
    FormattedTextControl = _FormattedTextControl
    ScrollbarMargin = _ScrollbarMargin
    Dialog = _Dialog
    Frame = _Frame
    TextArea = _TextArea

    _interactive_imports_done = True


# biblatex-arv vid crossref: förälderns titelfält blir barnets boktitelfält,
# och fält som identifierar själva föräldern (DOI, ISBN, fil, sammanfattning)
# ärvs inte, eftersom kapitlet annars får bokens DOI som egen länk.
CROSSREF_TITLE_MAP = {
    "title": "booktitle",
    "subtitle": "booksubtitle",
    "titleaddon": "booktitleaddon",
}
CROSSREF_CONTAINED_TYPES = {
    "incollection", "inbook", "inproceedings", "bookinbook",
    "suppbook", "suppcollection", "inreference",
}
# Det ett kapitel (eller annan del av en volym) ärver: bara det som behövs för
# att beskriva volymen i kapitlets referens. Fält som beskriver själva boken
# (note, annotate, addendum, isbn, rights …) ärvs inte; annars skrev
# Schweitzer2026 ut förälderns "[Open access … Print-ISBN …]" som sin egen.
# Upplaga ingår, eftersom APA anger den i kapitelreferensen, och author, så att
# ett @inbook i en monografi får bokens författare (biblatex gör likadant).
CROSSREF_CONTAINED_FIELDS = {
    "author", "editor", "editortype", "bookauthor", "publisher", "organization",
    "year", "date", "series", "volume", "edition", "booktitle",
    "booksubtitle", "booktitleaddon", "location", "address", "language",
}
# biblatex-arv periodical -> article/suppperiodical: numrets title är
# tidskriftens namn och blir barnets journaltitle. Bara en vitlista ärvs;
# numrets editor, note, series, file m.m. beskriver numret, inte artikeln,
# och okända fält (t.ex. pdfpageoffset) ska aldrig följa med.
PERIODICAL_TITLE_MAP = {
    "title": "journaltitle",
    "subtitle": "journalsubtitle",
    "titleaddon": "journaltitleaddon",
}
PERIODICAL_CHILD_TYPES = {"article", "suppperiodical"}
PERIODICAL_INHERIT_FIELDS = {
    "year", "date", "month", "volume", "number", "issue", "issn", "language",
    "journal", "journaltitle",
}
CROSSREF_SKIP = {
    "crossref", "xref", "ids", "entrytype", "shorttitle", "shorthand",
    "doi", "isbn", "url", "urldate", "file", "abstract", "keywords",
    "pagetotal", "owner", "timestamp", "modificationdate", "date-added",
    "date-modified", "creationdate", "label", "sortkey",
}


def resolve_crossrefs_dict(entries):
    """Löser crossref på dict-nivå (efter sammanslagning av flera .bib-filer).

    Barnets egna fält vinner alltid. Uppslag av förälderns nyckel är
    skiftlägesokänsligt, som i biber.
    """
    by_lower = {k.lower(): v for k, v in entries.items()}
    for entry in entries.values():
        ref = entry.get("crossref", "").strip("{} ")
        parent = by_lower.get(ref.lower()) if ref else None
        if not parent:
            continue
        # Titelflytten gäller bara delar av en samlingsvolym (som i biblatex);
        # en bok som crossrefar en annan bok ärver titeln som vanligt.
        contained = entry.get("entrytype", "").lower() in CROSSREF_CONTAINED_TYPES
        from_periodical = (
            entry.get("entrytype", "").lower() in PERIODICAL_CHILD_TYPES
            and parent.get("entrytype", "").lower() == "periodical"
        )
        # journal och journaltitle är ett par, som year/date: har barnet ett
        # av dem ärvs varken numrets title (med subtitle/titleaddon) eller
        # förälderns journal/journaltitle, annars skuggar de barnets eget.
        own_journal = bool(entry.get("journal") or entry.get("journaltitle"))
        if from_periodical and not own_journal:
            for src, dst in PERIODICAL_TITLE_MAP.items():
                val = parent.get(src)
                if val and not entry.get(dst):
                    entry[dst] = val
        if contained:
            for src, dst in CROSSREF_TITLE_MAP.items():
                val = parent.get(src)
                if val and not entry.get(dst):
                    entry[dst] = val
        # year och date är ett par: har barnet det ena ärvs inget av dem,
        # annars skuggar förälderns year barnets date.
        own_date = bool(entry.get("year") or entry.get("date"))
        for fkey, val in parent.items():
            if fkey in CROSSREF_SKIP or (contained and fkey in CROSSREF_TITLE_MAP):
                continue
            if from_periodical and (
                fkey not in PERIODICAL_INHERIT_FIELDS
                or (own_journal and fkey in ("journal", "journaltitle"))
            ):
                continue
            if own_date and fkey in ("year", "date"):
                continue
            if fkey.startswith("bdsk-"):
                continue
            if contained and fkey not in CROSSREF_CONTAINED_FIELDS:
                continue
            if val and not entry.get(fkey):
                entry[fkey] = val
    return entries


def library_to_dict(library):
    """Konverterar bibtexparser Library till dict-format."""
    result = {}
    for entry in library.entries:
        entry_dict = {"entrytype": entry.entry_type}
        for field_key, field in entry.fields_dict.items():
            # Fältnamn i BibTeX är skiftlägesokänsliga (biber och bibtex läser
            # AUTHOR som author), men resten av bibber slår upp dem med små
            # bokstäver; utan detta blev en post med AUTHOR = och TITLE =
            # "Unknown. (u.å.). Untitled." (#19). Skulle samma fält stå två
            # gånger med olika skiftläge vinner det första som inte är tomt,
            # som för nycklar; ett tomt `author = {}` får inte skugga ett
            # senare AUTHOR med innehåll.
            name = field_key.lower()
            if name not in entry_dict or not str(entry_dict[name]).strip():
                entry_dict[name] = field.value
        result[entry.key] = entry_dict  # Original case!
    return result


# -------------------------------------------------
# Globala
# -------------------------------------------------
collections.Iterable = collections.abc.Iterable

CACHE_DIR = os.path.expanduser(os.environ.get("BIBBER_CACHE_DIR", "~/.cache/bibber/"))
os.makedirs(CACHE_DIR, exist_ok=True)

HISTORY_FILE = os.path.join(CACHE_DIR, "history.txt")

DEBUG_MODE = False
VERBOSE_MODE = False

bib_data = None
bib_dirs = {}  # citekey -> kataloger som postens relativa filsökvägar utgår från
processed_entries_cache = None
last_shown_results = []
original_results = []  # Håller ursprungliga resultat innan filtrering
text_area = None



LANGUAGE = "en"
STYLES = ("apa", *bibber_csl.STYLES)
STYLE = "apa"
# Översatta titlar som inte ska skrivas ut: alla (--no-translation utan
# nycklar) eller bara dessa nycklar, i gemener.
NO_TRANSLATION_ALL = False
NO_TRANSLATION_KEYS = set()
COMPACT_MAX_CHARS = 95  # hård max-längd i kompakt vy
CACHE_KEEP = 5  # antal cachefiler (bib-kombinationer/versioner) som sparas
CACHE_TMP_MAX_AGE = 600  # sekunder; json.dump av 2,7 MB tog 0,02 s (mätt 2026-11-28), så marginalen är stor
CACHE_VERSION = "6"  # Bump vid ändringar i cache-format (3: sökindex, 4: crossref-arv, 5: fältnamn med små bokstäver, 6: NFC-normaliserat sökindex)

# -------------------------------------------------
# Argument-parsning
# -------------------------------------------------
def _release_version(root):
    """Versionen i pyproject.toml bredvid källfilen, annars den installerade
    paketversionen. Källträdet går först: en checkout som körs direkt ska ange
    sin egen version, inte den som råkar vara installerad i miljön. Finns
    pyproject.toml men saknar version är svaret 'unknown', av samma skäl."""
    if os.path.exists(os.path.join(root, "pyproject.toml")):
        return _pyproject_version(root) or "unknown"
    try:
        from importlib.metadata import PackageNotFoundError, version
        try:
            return version("bibber")
        except PackageNotFoundError:
            return ""
    except ImportError:
        return ""


def _pyproject_version(root):
    try:
        with open(os.path.join(root, "pyproject.toml"), encoding="utf-8") as f:
            in_project = False
            for line in f:
                stripped = line.strip()
                if stripped.startswith("["):
                    in_project = stripped == "[project]"
                elif in_project:
                    m = re.match(r'version\s*=\s*"([^"]+)"', stripped)
                    if m:
                        return m.group(1)
    except OSError:
        pass
    return ""


# Miljövariabler som får git att läsa ett annat förråd än det -C pekar på,
# t.ex. när bibber körs från en git-hook i ett annat repo.
_GIT_REPO_ENV = ("GIT_DIR", "GIT_WORK_TREE", "GIT_INDEX_FILE", "GIT_COMMON_DIR",
                 "GIT_OBJECT_DIRECTORY", "GIT_ALTERNATE_OBJECT_DIRECTORIES",
                 "GIT_NAMESPACE", "GIT_CEILING_DIRECTORIES", "GIT_DISCOVERY_ACROSS_FILESYSTEM")


def _git(root, *args):
    env = {k: v for k, v in os.environ.items() if k not in _GIT_REPO_ENV}
    try:
        out = subprocess.run(["git", "-C", root, *args], capture_output=True,
                             text=True, timeout=5, check=False, env=env)
    except (OSError, subprocess.SubprocessError):
        return None
    return out.stdout.strip() if out.returncode == 0 else None


def version_string():
    """'0.1.0' när HEAD bär taggen v0.1.0, annars '0.1.0+abc1234'; samma regel
    som bifrost (R/utils_version.R). Git frågas bara i bibbers eget källträd,
    aldrig i arbetskatalogen: där kan en annan checkout ge sin SHA till en
    sträng som påstår sig beskriva bibber. Utan .git (installerat paket) är
    versionen den släppta; med .git men utan svar från git blir den
    '+unknown', så att ett utvecklingsträd aldrig ser ut som en release."""
    root = os.path.dirname(os.path.realpath(__file__))
    release = _release_version(root) or "0.0.0"
    # I en worktree är .git en fil med en gitdir-pekare, inte en katalog.
    if not os.path.exists(os.path.join(root, ".git")):
        return release
    sha = _git(root, "rev-parse", "--short=7", "HEAD")
    if not sha:
        return f"{release}+unknown"
    tags = (_git(root, "tag", "--points-at", "HEAD") or "").split()
    return release if f"v{release}" in tags else f"{release}+{sha}"


class _VersionAction(argparse.Action):
    """--version räknar fram strängen först när flaggan används, så att git
    inte anropas vid varje körning."""
    def __init__(self, option_strings, dest, **kwargs):
        super().__init__(option_strings, dest, nargs=0, **kwargs)

    def __call__(self, parser, namespace, values, option_string=None):
        print(f"bibber {version_string()}")
        parser.exit()


def parse_args():
    """Parsar kommandoradsargument med argparse."""
    parser = argparse.ArgumentParser(
        description="Bibber - BibTeX-sökverktyg",
        epilog="""
Interaktiva kommandon:
  ladda <fil>      : Ladda .bib
  sök <termer>     : Standardsökning
  sc <termer> [n]  : Kompakt sökning
  kopiera <index>  : Kopiera referens
  nyckel <index>   : Kopiera citekey
  öppna <index>    : Öppna den länkade filen
  lang <sv|en>     : Byt språk
  hjälp            : Hjälptext
  avsluta          : Avsluta
""",
        formatter_class=argparse.RawDescriptionHelpFormatter
    )
    parser.add_argument("query", nargs="*", help="Söktermer")
    parser.add_argument("-q", "--query", action="append", dest="queries", metavar="SÖKNING",
                        help="Sökning i listläge; kan upprepas, och varje värde får bära "
                             "flera sökningar åtskilda med '|'. Varje sökning ger sin "
                             "bästa träff, och listan sorteras som en APA-referenslista "
                             "(gäller även en enda -q)")
    parser.add_argument("-f", "--format", choices=["apa", "bib"],
                        help="apa: referens som text (default); bib: posten som BibTeX")
    parser.add_argument("--style", choices=STYLES,
                        help="Referensstil (default: apa). chicago: Chicago author-date, "
                             "alltid på engelska; kräver pandoc, och listor från "
                             "-k/--keys/-q sorteras av stilen")
    # extend, inte standardvärdet store: annars ersätter varje upprepad -k den
    # förra, och "-k A -k B" skrev tyst bara ut B.
    parser.add_argument("-k", "--key", nargs="+", action="extend", metavar="KEY",
                        help="Hämta en eller flera citation keys direkt; en referens "
                             "per stycke i given ordning. -k kan upprepas")
    parser.add_argument("--keys", metavar="FIL",
                        help="Fil med en citation key per rad (tomma rader och "
                             "#-kommentarer hoppas över); '-' läser stdin")
    parser.add_argument("--open", action="store_true",
                        help="Öppna filen som är länkad till posten (fältet file) i "
                             "systemets program i stället för att skriva referensen; "
                             "kräver -k eller --keys. Saknar posten egen fil öppnas "
                             "crossref-förälderns")
    parser.add_argument("--key-only", action="store_true",
                        help="Skriv citation keys i stället för referenser, en per rad "
                             "(för -1, -n och flersökning), t.ex. för att pipa vidare "
                             "till --keys -")
    parser.add_argument("--lang", choices=["sv", "en"],
                        help="Språk för den här körningen (sparas inte; "
                             "interaktiva 'lang' sparar)")
    # Två flaggor i stället för en med nargs="*": en sådan sväljer söktermer och
    # en positionell .bib-fil som står efter den, och "--no-translation fil.bib"
    # renderade då tyst ur standardbiblioteket.
    parser.add_argument("--no-translation", action="store_true",
                        help="Skriv inte ut översatta titlar (title_translation_<språk>)")
    parser.add_argument("--no-translation-for", action="append", metavar="KEY",
                        help="Skriv inte ut översättningen för den här posten "
                             "(nyckel eller alias i ids); kan upprepas")
    parser.add_argument("-1", "--one", action="store_true",
                        help="Icke-interaktivt: ge första träffen och avsluta (genväg för -n1)")
    parser.add_argument("-n", "--num", type=int, metavar="N",
                        help="Icke-interaktivt: visa N bästa träffar och avsluta")
    parser.add_argument("-i", "--interactive", action="store_true",
                        help="Fråga om alla sökningar vid flersökning, även säkra")
    parser.add_argument("--no-interactive", action="store_true",
                        help="Hoppa över osäkra sökningar i stället för att fråga "
                             "(även på en terminal)")
    parser.add_argument("-V", "--version", action=_VersionAction,
                        help="Visa version och avsluta (x.y.z på en release, "
                             "x.y.z+commit annars)")
    parser.add_argument("-v", "--verbose", action="store_true",
                        help="Visa extra information (t.ex. 'Laddar fil...')")
    parser.add_argument("-d", "--debug", action="store_true",
                        help="Debug-läge")
    parser.add_argument("-b", "--bibfile", action="append", metavar="FIL",
                        help=".bib-fil att ladda; upprepa för flera. Vid samma "
                             "nyckel vinner den fil som anges först")
    parser.add_argument("--lint", action="store_true",
                        help="Varna för misstänkta namn i de laddade .bib-filerna "
                             "i stället för att skriva referenser; exitkod 0 utan "
                             "fynd, 1 vid fynd (R3 är en informationsrad), 2 utan data")
    # parse_intermixed_args: positionals split by an option (`fil.bib -n1 term`)
    # are collected into one list; parse_args() rejected the second run.
    return parser.parse_intermixed_args()

# -------------------------------------------------
# 1) Fil & hjälp
# -------------------------------------------------
def save_last_used_file(file_path):
    """Sparar senast använda fil(er); en lista när flera -b angavs."""
    if isinstance(file_path, (list, tuple)) and len(file_path) == 1:
        file_path = file_path[0]
    last_used = os.path.join(CACHE_DIR, "last_used_bibfile.json")
    with open(last_used, "w") as f:
        json.dump({"last_used": file_path}, f)

def default_bib_file():
    """Standardfilen när -b saknas: $BIBBER_BIB, annars första raden som inte
    är tom eller en #-kommentar i $XDG_CONFIG_HOME/bibber/default_bib
    (~/.config/bibber/default_bib).
    Finns ingen av dem används den senast använda filen. Sökvägen låg förut
    hårdkodad i koden, vilket band verktyget till en enda användares bibliotek."""
    env = os.environ.get("BIBBER_BIB", "").strip()
    if env:
        return os.path.expanduser(env)
    conf_dir = os.environ.get("XDG_CONFIG_HOME") or "~/.config"
    conf = os.path.join(os.path.expanduser(conf_dir), "bibber", "default_bib")
    try:
        with open(conf, encoding="utf-8") as f:
            for line in f:
                line = line.strip()
                if line and not line.startswith("#"):
                    return os.path.expanduser(line)
    except OSError:
        pass
    return ""


def get_last_used_file():
    last_used = os.path.join(CACHE_DIR, "last_used_bibfile.json")
    if os.path.exists(last_used):
        try:
            with open(last_used, "r") as f:
                data=json.load(f)
                return data.get("last_used")
        except (OSError, json.JSONDecodeError):
            pass
    return None

def _script_digest():
    """md5 av bibber.py självt; tom sträng om filen inte går att läsa."""
    try:
        return md5sum(os.path.realpath(__file__))
    except OSError:
        return ""


def _prune_cache(keep):
    """Behåller de `keep` senast använda cachefilerna och tar bort resten.

    Varje ändring av en .bib-fil eller av bibber.py ger en ny cachefil
    (~2,5 MB för kallor.bib); utan gallring växte ~/.cache/bibber till
    52 MB (2026-11-07). Bara filer vars namn är en md5-summa rörs, så
    lang.json och last_used_bibfile.json står kvar.

    Temporärfiler från save_to_cache (`<md5>.json.<pid>.tmp`) tas också
    bort, men först när de är äldre än CACHE_TMP_MAX_AGE. En sådan fil
    blir kvar om processen dödas mellan skrivningen och os.replace
    (SIGKILL, strömavbrott), och är lika stor som en hel cachefil (#15).
    Åldersgränsen skyddar en skrivning som en annan bibber-process gör
    just nu; att i stället fråga om pid:en lever vore opålitligt, eftersom
    pid:ar återanvänds.
    """
    try:
        names = os.listdir(CACHE_DIR)
    except OSError:
        return  # gallring är städning, aldrig ett skäl att fallera
    cutoff = time.time() - CACHE_TMP_MAX_AGE
    for n in names:
        if not re.fullmatch(r"[0-9a-f]{32}\.json\.\d+\.tmp", n):
            continue
        path = os.path.join(CACHE_DIR, n)
        try:
            if os.path.getmtime(path) < cutoff:
                os.remove(path)
        except OSError:
            pass  # en annan process hann före; fortsätt med nästa
    try:
        cache_names = [n for n in names
                       if re.fullmatch(r"[0-9a-f]{32}\.json", n)]
        paths = sorted((os.path.join(CACHE_DIR, n) for n in cache_names),
                       key=os.path.getmtime, reverse=True)
        for old in paths[keep:]:
            os.remove(old)
    except OSError:
        pass  # gallring är städning, aldrig ett skäl att fallera


def md5sum(file_path):
    if not os.path.isfile(file_path):
        raise FileNotFoundError(f"Filen finns inte: {file_path}")
    with open(file_path,"rb") as fp:
        return hashlib.md5(fp.read()).hexdigest()

def _read_bib_bytes(file_path):
    """Läser en .bib-fil som bytes (en enda läsning, se load_bibtex)."""
    if not os.path.isfile(file_path):
        raise FileNotFoundError(f"Filen finns inte: {file_path}")
    with open(file_path, "rb") as fp:
        return fp.read()


def _decode_bib(data):
    """Bytes -> text som bibtexparser.parse_file läser den: UTF-8 och
    universella radslut (open() i textläge gör \\r\\n och \\r till \\n)."""
    return data.decode("utf-8").replace("\r\n", "\n").replace("\r", "\n")


def load_from_cache(cache_file):
    """Laddar cache och returnerar (entries, search_index, sources), eller None för alla tre."""
    try:
        with open(cache_file, "r") as f:
            cached = json.load(f)
            if isinstance(cached, dict) and cached.get("version") == CACHE_VERSION:
                return cached["entries"], cached.get("search_index"), cached.get("sources")
            return None, None, None  # Gammal cache-version
    except (OSError, json.JSONDecodeError):
        return None, None, None


def save_to_cache(data, cache_file, search_index=None, sources=None):
    """Sparar bib-data, valfritt sökindex och posternas ursprung till cache.

    sources är {citekey: filens plats i -b-ordningen}, inte en sökväg: cachen
    nycklas på innehåll, så samma .bib i en annan katalog läser samma cache."""
    cache_obj = {"version": CACHE_VERSION, "entries": data, "sources": sources or {}}
    if search_index is not None:
        cache_obj["search_index"] = search_index
    # Atomisk skrivning: en samtidig läsare ser antingen ingen fil eller hela
    # filen, aldrig en halvskriven.
    tmp = f"{cache_file}.{os.getpid()}.tmp"
    try:
        with open(tmp, "w") as f:
            json.dump(cache_obj, f)
        os.replace(tmp, cache_file)
    finally:
        if os.path.exists(tmp):
            os.remove(tmp)

# Global instans för LaTeX-konvertering (undvik att skapa ny varje gång)
_latex_converter = LatexNodes2Text()


def _escape_percent(raw):
    """Ett oskyddat % är en kommentar i LaTeX: resten av fältet föll bort."""
    return re.sub(r"(?<!\\)%", r"\\%", raw)


# Tecken som pylatexenc saknar och annars tappar utan att säga det.
_LATEX_SYMBOLS = {"S": "§", "P": "¶", "copyright": "©", "pounds": "£"}


def safe_latex_to_text(x):
    try:
        x = re.sub(r"(?<!\\)\\(S|P|copyright|pounds)(?![A-Za-z])",
                   lambda m: _LATEX_SYMBOLS[m[1]], x or "")
        return _latex_converter.latex_to_text(_escape_percent(x))
    except Exception:
        return x or ""

def copy_to_clipboard(txt):
    _ensure_interactive_imports()
    try:
        pyperclip.copy(txt)
    except Exception:
        pass

def debug_log(message):
      if DEBUG_MODE:
            # stderr: stdout är datakanalen (--key-only | --keys -)
            print(f"[DEBUG] {message}", file=sys.stderr)

# -------------------------------------------------
# 2) Språk
# -------------------------------------------------
def load_language_setting():
    global LANGUAGE
    fn= os.path.join(CACHE_DIR,"lang.json")
    if os.path.exists(fn):
        try:
            with open(fn,"r") as f:
                data=json.load(f)
                if "language" in data:
                    LANGUAGE=data["language"]
        except (OSError, json.JSONDecodeError):
            pass

def save_language_setting(lang):
    global LANGUAGE
    LANGUAGE= lang.lower()
    fn= os.path.join(CACHE_DIR,"lang.json")
    with open(fn,"w") as f:
        json.dump({"language":LANGUAGE}, f)

# -------------------------------------------------
# 3) BibTeX-laddning
# -------------------------------------------------
def _build_search_index(entries):
    """Bygger sökindex med normaliserad text (hanterar LaTeX/umlauts)."""
    search_index = []
    for i, e in enumerate(entries.values()):
        t = safe_latex_to_text(e.get("title", ""))
        if e.get("entrytype", "").lower() == "periodical":
            t += " " + _work_title(e)  # numrets titel, som referensen börjar med
        a = safe_latex_to_text(e.get("author", e.get("editor", "Unknown")))
        j = safe_latex_to_text(e.get("journaltitle", e.get("journal", e.get("booktitle", ""))))
        # NFC: sökningen normaliseras också, så NFC och NFD ger samma träff.
        combined = unicodedata.normalize("NFC", f"{t} {a} {j}").lower()
        search_index.append(combined)
    return search_index


def _bib_dirs(file_paths, sources):
    """{citekey: [katalogen där .bib-filen angavs, katalogen den ligger i]}.
    De skiljer sig när .bib-filen är en symlänk."""
    dirs = [list(dict.fromkeys(os.path.dirname(f(p))
                               for f in (os.path.abspath, os.path.realpath)))
            for p in file_paths]
    return {key: dirs[i] for key, i in sources.items()}


def load_bibtex(file_paths, verbose=None):
    """
    Laddar en eller flera BibTeX-filer.

    Args:
        file_paths: Sökväg eller lista av sökvägar. Vid samma nyckel i flera
            filer vinner den fil som kommer FÖRST, så en lokal fil med
            anpassade poster läggs före den gemensamma (-b lokal.bib -b kallor.bib).
            Crossref löses över alla filer efter sammanslagningen.
        verbose: Om True, visa laddningsmeddelanden. Om None, använd VERBOSE_MODE.
    """
    global bib_data, bib_dirs, processed_entries_cache
    if verbose is None:
        verbose = VERBOSE_MODE

    if isinstance(file_paths, str):
        file_paths = [file_paths]
    file_paths = [os.path.expanduser(f) for f in file_paths]
    # Varje fil läses en gång: md5 och parsning görs på samma bytes. Med en
    # läsning för nyckeln och en för parsningen kunde en fil som skrevs om
    # däremellan (vyasa skriver kallor.bib) hamna i cachen under det gamla
    # innehållets nyckel, och den posten lästes sedan som giltig.
    try:
        raw = [_read_bib_bytes(f) for f in file_paths]
    except FileNotFoundError as e:
        print(f"Error loading bib: {e}", file=sys.stderr)
        return
    digests = [hashlib.md5(b).hexdigest() for b in raw]
    # Cachen bär färdigresolvad data (crossref-arv), så nyckeln innehåller
    # även skriptets egen hash: en ändrad arvsregel ger då ny cache utan att
    # någon behöver komma ihåg att bumpa CACHE_VERSION.
    cache_id = hashlib.md5("|".join([_script_digest()] + digests).encode()).hexdigest()
    cfile = os.path.join(CACHE_DIR, cache_id + ".json")
    shown = ", ".join(file_paths)

    cached_entries, cached_index, sources = load_from_cache(cfile)
    if cached_entries:
        try:
            os.utime(cfile)  # senast använd, för gallringen i _prune_cache
        except OSError:
            pass
        if DEBUG_MODE:
            print(f"[DEBUG] Loading from cache: {cfile}", file=sys.stderr)
        bib_data = cached_entries
        bib_dirs = _bib_dirs(file_paths, sources or {})
        # Återställ sökindex från cache
        if cached_index:
            processed_entries_cache = [(i, s) for i, s in enumerate(cached_index)]
        else:
            processed_entries_cache = None
        if verbose:
            if LANGUAGE == "sv":
                print(f"Laddar senast använda fil: {shown}", file=sys.stderr)
            else:
                print(f"Loading last used file: {shown}", file=sys.stderr)
        save_last_used_file(file_paths)
    else:
        try:
            merged = {}
            sources = {}
            seen_lower = set()
            for i, (file_path, data) in enumerate(zip(file_paths, raw)):
                if verbose:
                    if LANGUAGE == "sv":
                        print(f"Laddar fil: {file_path}", file=sys.stderr)
                    else:
                        print(f"Loading file: {file_path}", file=sys.stderr)
                library = bibtexparser.parse_string(_decode_bib(data))
                if library.failed_blocks:
                    print(f"Varning: {len(library.failed_blocks)} parsningsfel i {file_path}",
                          file=sys.stderr)
                for key, entry in library_to_dict(library).items():
                    if key.lower() in seen_lower:
                        continue  # tidigare fil vinner
                    seen_lower.add(key.lower())
                    merged[key] = entry
                    sources[key] = i
            bib_data = resolve_crossrefs_dict(merged)
            bib_dirs = _bib_dirs(file_paths, sources)

            # Bygg och cacha sökindex
            search_index = _build_search_index(bib_data)
            processed_entries_cache = [(i, s) for i, s in enumerate(search_index)]

            save_to_cache(bib_data, cfile, search_index, sources)
            _prune_cache(keep=CACHE_KEEP)
            save_last_used_file(file_paths)
        except Exception as e:
            print(f"Error loading bib: {e}", file=sys.stderr)
            return

# -------------------------------------------------
# 4) En förenklad APA, tar hänsyn till LANGUAGE
# -------------------------------------------------
# Språkberoende etiketter för APA 7. Svenska följer de svenska
# APA-anvisningarna (I, Red., s., uppl., u.å.).
APA_LABELS = {
    "sv": {
        "no_date": "u.å.", "ed1": "Red.", "edn": "Red.", "in": "I",
        # UU2026apa7oversatta: "(M. Björkman, övers.)", "(J. Strachey, red. & övers.)"
        "trans": "övers.", "ed1_trans": "red. & övers.", "edn_trans": "red. & övers.",
        "original": "Originalarbete publicerat {year}",
        "page": "s.", "pages": "s.", "edition": "uppl.",
        "phd": "Doktorsavhandling", "lic": "Licentiatuppsats",
        "master": "Masteruppsats", "thesis": "Examensarbete",
        "retrieved": "Hämtad {date} från {url}",
        "report_no": "{label} {number}",
        "resreport": "Forskningsrapport", "techreport": "Teknisk rapport",
        "amended": "ändrad t.o.m. {version}",
        # UU2026apa7programvara; KIB2025apa7 ("(Version 2) [Dataset]")
        "software": " [Programvara]", "dataset": " [Dataset]",
        # Helt tidskriftsnummer (HV2026apa7artiklar, "Specifikt nummer i en
        # tidskrift").
        "issue": " [Tidskriftsnummer]",
        # 'and others' i BibTeX blir 'et al.'; LUB2026apa7rapporter använder
        # 'et al.' även i svensk text (texthänvisningen "Lundqvist et al.,
        # 2008"), inte 'm. fl.'.
        "etal": "et al.",
        # Lint (#33): varningar, aldrig rättningar
        "lint_r1": "möjligt organisationsnamn; klamra namnet",
        "lint_r2": "efternamnet är en ensam initial och namnet saknar komma",
        "lint_r3": "suffix räddat från fel position (informationsrad)",
        "lint_r5": "partikel sist i förnamnsdelen",
        "lint_r6": "fler komman än ett namn har; saknas 'and'?",
        "lint_r7": "förnamnet slutar med bindestreck",
        "lint_r8": "hopskriven partikel eller felversaliserat efternamn",
        "lint_suggestion": "förslag: {form}",
    },
    "en": {
        "no_date": "n.d.", "ed1": "Ed.", "edn": "Eds.", "in": "In",
        # UU2026apa7translations: "(J. Strachey, Ed. & Trans.)"
        "trans": "Trans.", "ed1_trans": "Ed. & Trans.", "edn_trans": "Eds. & Trans.",
        "original": "Original work published {year}",
        "page": "p.", "pages": "pp.", "edition": "ed.",
        "phd": "Doctoral dissertation", "lic": "Licentiate thesis",
        "master": "Master's thesis", "thesis": "Thesis",
        "retrieved": "Retrieved {date}, from {url}",
        "report_no": "{label} No. {number}",
        "resreport": "Research report", "techreport": "Technical report",
        "amended": "amended up to and including {version}",
        # UU2026apa7software; KIB2025apa7 ("(Version 2) [Dataset]")
        "software": " [Computer software]", "dataset": " [Dataset]",
        # Den engelska beteckningen [Special issue] (Radboud2026apa7journals)
        # gäller bara specialnummer. Att numret är ett sådant måste posten säga
        # (titleaddon); ett nummer med tema är inte nödvändigtvis det.
        "issue": "",
        "etal": "et al.",
        "lint_r1": "possible organization name; brace the name",
        "lint_r2": "the surname is a lone initial and the name has no comma",
        "lint_r3": "suffix rescued from the wrong position (informational)",
        "lint_r5": "particle at the end of the given name",
        "lint_r6": "more commas than a name has; missing 'and'?",
        "lint_r7": "the given name ends with a hyphen",
        "lint_r8": "glued particle or mis-capitalized surname",
        "lint_suggestion": "suggestion: {form}",
    },
}

# Rapporter (@report, @techreport). APA 7: kursiv titel, därefter rapportens
# beteckning i parentes och utgivaren om den inte är författaren. Formen följer
# Lunds universitetsbiblioteks APA 7-guide (Rapporter, uppdaterad 2026-05-21):
#   Rapportens titel (Rapport 5786). Utgivare. URL
# och på engelska APA:s exempel "(NIH Publication No. 02-2650)" (Normandale
# Community College, Quick Guide to APA References, rev. okt 2025).
# Beteckningen är type eller series följt av number; biblatex typnycklar
# (resreport, techreport) översätts. Utan type och series står numret ensamt:
# en etikett som "Rapport" hittas inte på, eftersom numret ofta är ett
# diarienummer. En serie utan nummer står i parentes som i Lunds mall; en typ
# utan nummer är en beskrivning och står i hakparentes. Finns både serie och
# typ hör numret till serien, och typen blir beskrivningen.
REPORT_TYPES = {"report", "techreport"}
REPORT_TYPE_KEYS = {"resreport": "resreport", "techreport": "techreport"}


def _report_designation(entry):
    """(parentes, hakparentes) för en rapport, t.ex. ('Rapport 5786', '')."""
    lab = _labels()
    raw_type = safe_latex_to_text(entry.get("type", "")).strip()
    key = REPORT_TYPE_KEYS.get(raw_type.lower())
    rtype = lab[key] if key else raw_type
    rtype = rtype[0].upper() + rtype[1:] if rtype else ""
    series = safe_latex_to_text(entry.get("series", "")).strip()
    number = safe_latex_to_text(entry.get("number", "")).strip()
    if series:
        paren = lab["report_no"].format(label=series, number=number) if number else series
        return paren, rtype
    if number:
        if not rtype:
            return number, ""
        return lab["report_no"].format(label=rtype, number=number), ""
    return "", rtype


# biblatex-typnycklar i fältet `type` och vilken etikett de motsvarar.
THESIS_TYPE_KEYS = {
    "phdthesis": "phd", "phd": "phd", "doctoral": "phd",
    "licentiatethesis": "lic", "licthesis": "lic",
    "mathesis": "master", "mastersthesis": "master", "masterthesis": "master",
}


def _labels():
    return APA_LABELS.get(LANGUAGE, APA_LABELS["en"])


def _msg(sv, en):
    """Meddelandet på utskriftens språk (--lang)."""
    return sv if LANGUAGE == "sv" else en


# Osynligt tecken (WORD JOINER) framför ett klamrat ord, så att
# versaliseringen inte ser bokstaven. Tas bort innan titeln lämnar _join_title.
_KEEP_CASE = "\u2060"


def _cap_after_colon(text):
    """APA: versal på första bokstaven efter kolon i titel. Inget annat ändras."""
    return re.sub(rf":(\s+)([^\w{_KEEP_CASE}]*)(\w)",
                  lambda m: f":{m.group(1)}{m.group(2)}{m.group(3).upper()}", text)


def _mark_protected(raw):
    """Märker '{shiny}' först i titeln och efter kolon: klamrar skyddar ordets
    versalisering (Kime2024biblatex320, bibtexcaseprotection), så 'shiny' får
    inte bli 'Shiny'."""
    return re.sub(r"((?:^|:\s)(?:\s|\{|\\[A-Za-z]+\{)*)\{(?=[^\W\d_])",
                  rf"\1{{{_KEEP_CASE}", raw or "")


def _join_title(main, sub):
    """Huvudtitel + undertitel med kolon, första bokstaven versal om ordet inte
    är klamrat."""
    main = safe_latex_to_text(_mark_protected(main)).strip()
    sub = safe_latex_to_text(_mark_protected(sub)).strip()
    if sub:
        sub = sub[0].upper() + sub[1:]
        if not main:
            main = sub
        elif main.rstrip()[-1] in "?!":
            # APA: en titel som slutar på ? eller ! får inget kolon
            main = f"{main.rstrip()} {sub}"
        else:
            main = f"{main.rstrip(' :')}: {sub}"
    if main:
        main = main[0].upper() + main[1:]
    return _cap_after_colon(main).replace(_KEEP_CASE, "")


def _unbracket(raw):
    """Tar bort hakparenteser som omsluter HELA värdet, så att de inte
    dubbleras när bibber sätter egna: '[Recension]' blir 'Recension', men
    '[A] och [B]' lämnas orört (de yttre klamrarna hör inte ihop)."""
    if not (raw.startswith("[") and raw.endswith("]")):
        return raw
    depth = 0
    for i, ch in enumerate(raw):
        if ch == "[":
            depth += 1
        elif ch == "]":
            depth -= 1
            if depth == 0 and i < len(raw) - 1:
                return raw
    return raw[1:-1].strip()


def _work_title(entry):
    """Verkets egen titel: den som skrivs ut i titelledet och sorteras på.

    I ett @periodical är `title` tidskriftens namn och `issuetitle` numrets
    titel (biblatex); `issuetheme` är vyasas fält för temat. Saknas båda
    sorteras numret på tidskriftens namn."""
    if entry.get("entrytype", "").lower() == "periodical":
        issue = _join_title(entry.get("issuetitle", "") or entry.get("issuetheme", ""),
                            entry.get("issuesubtitle", ""))
        if issue:
            return issue
    return _join_title(entry.get("title", ""), entry.get("subtitle", ""))


def _titleaddon(entry):
    """`titleaddon` som APA-beskrivning i hakparentes direkt efter titeln:
    'Smältdegel och mångkultur? [Recension av …].' (Purdue OWL, APA 7 Review).
    Beskrivningen hör till titelelementet, så punkten står efter hakparentesen,
    också när titeln slutar på ? eller !. Klamrar som redan står i fältet tas
    bort, så att de inte dubbleras."""
    raw = _unbracket(safe_latex_to_text(entry.get("titleaddon", "")).strip())
    return f" [{raw}]" if raw else ""


def _translation(entry, key=None, lang=None):
    """Översättningen av titeln till målspråket, i hakparentes direkt efter
    originaltiteln: 'Essentialism i religionsundervisningen [Essentialism in
    teaching religion]'. Fältet title_translation_<språk> bär hela den översatta
    titeln (titel och undertitel); syntaxen är biblatex-ms (Kime2023biblatexms40,
    s. 161). Målspråket är utskriftens språk (--lang): APA 7 översätter titeln
    till den citerande textens språk, och titlar på engelska, danska och norska
    översätts inte i svensk text (LUB2026apa7otherlang, LUB2026apa7annatsprak).
    Det senare följer av datat: posten har då inget sv-fält. Hakparentesen är
    inte kursiv, också när originaltiteln är det (biblatex-apa skriver origtitle
    och sedan title i hakparentes, apa.bbx rad 771-792). Samma modell som
    krissen_translation.sty i krissen-tex."""
    if NO_TRANSLATION_ALL:
        return ""
    # Undantaget gäller posten, oavsett om den anges med nyckel eller alias (ids).
    names = {a.strip().lower() for a in entry.get("ids", "").split(",") if a.strip()}
    if key:
        names.add(key.lower())
    if names & NO_TRANSLATION_KEYS:
        return ""
    raw = _unbracket(safe_latex_to_text(entry.get(f"title_translation_{lang or LANGUAGE}", "")).strip())
    return f" [{raw}]" if raw else ""


def _pages(raw):
    """Sidintervall med tankstreck (APA): 75-93 och 75--93 blir 75–93."""
    pp = (raw or "").replace("---", "–").replace("--", "–").strip()
    pp = re.sub(r"(?<=\w)\s*-\s*(?=\w)", "–", pp)
    return pp


def _page_label(pp):
    lab = _labels()
    if re.search(r"[–,]", pp):
        return lab["pages"]
    return lab["page"]


# Ett ord som redan säger att det är en upplaga, även sammansatt ('Nyuppl.',
# 'Jubileumsupplaga') och på norska och danska ('utgave', 'udgave', 'opplag').
# Hela ord: 'supplement', 'expedition' och 'Revised' räknas inte.
_EDITION_WORD = re.compile(
    r"\b(?:\w*(?:uppl|upplag\w+|utg|utg[åa]v\w+|udg|udgav\w+|opp?l(?:ag\w*)?)|\d*(?:edition(?:en|s)?|edn?|eds))\b",
    re.IGNORECASE)


def _edition(raw):
    """'2' → '2 uppl.' / '2nd ed.'; fritext lämnas som den är."""
    raw = safe_latex_to_text(raw or "").strip()
    if not raw:
        return ""
    lab = _labels()
    if raw.isdigit():
        if LANGUAGE == "sv":
            return f"{raw} {lab['edition']}"
        n = int(raw)
        suffix = "th" if 10 <= n % 100 <= 20 else {1: "st", 2: "nd", 3: "rd"}.get(n % 10, "th")
        return f"{n}{suffix} {lab['edition']}"
    if _EDITION_WORD.search(raw):
        return raw
    return f"{raw} {lab['edition']}"


def _tidy(text):
    """Städar skiljetecken i referenskroppen (inte i länken).

    - En titel som slutar på ? eller ! får ingen extra punkt, även genom kursiv:
      'religion?.' och '*religion?*.' blir 'religion?' och '*religion?*'.
    - Dubbla punkter slås ihop ('etc..' blir 'etc.'), men en ellips ('...')
      i författarlistan lämnas orörd.
    """
    text = " ".join(text.split())
    text = re.sub(r"([?!])(\*?)\.", r"\1\2", text)
    text = re.sub(r"(?<!\.)\.(\*?)\.(?!\.)", r".\1", text)
    return text


def _split_names(raw):
    """Delar en BibTeX-namnlista vid ' and ' utanför klamrar, före avkodning.

    Klamrarna är det enda som skiljer ett kollektivt namn från en person, och
    LaTeX-avkodningen tar bort dem. Alla som behöver namnen ska gå via denna."""
    raw = raw or ""
    sep = re.compile(r"\s+and\s+")
    parts, depth, start, i = [], 0, 0, 0
    while i < len(raw):
        c = raw[i]
        if c == "\\":  # \{ och \} öppnar eller stänger ingen grupp
            i += 2
            continue
        if c == "{":
            depth += 1
        elif c == "}":
            depth = max(depth - 1, 0)  # en lös } får inte stänga av delningen
        elif depth == 0:
            m = sep.match(raw, i)
            if m:
                parts.append(raw[start:i])
                i = start = m.end()
                continue
        i += 1
    parts.append(raw[start:])
    return [p.strip() for p in parts if p.strip()]


def _name_list(raw):
    """BibTeX-namnlista → (namn, trunkerad).

    Nyckelordet 'and others' sist i listan trunkerar den (biblatex-manualen,
    Kime2024biblatex320, avsnitt 2.2.1); det är alltså ingen person."""
    names = _split_names(raw)
    if names and names[-1].strip().casefold() == "others":
        return names[:-1], True
    return names, False


def _is_literal_name(name):
    """Sant om hela namnet är en enda klammergrupp: {Karlstads universitet, X}.

    '{von Neumann}, John' och '{A} {B}' är personnamn med klamrade delar."""
    if not (name.startswith("{") and name.endswith("}")):
        return False
    depth, i = 0, 0
    while i < len(name):
        c = name[i]
        if c == "\\":
            i += 2
            continue
        if c == "{":
            depth += 1
        elif c == "}":
            depth -= 1
            if depth == 0:
                return i == len(name) - 1
        i += 1
    return False


def _unless_author(value, raw_author):
    """Tom sträng om utgivaren är samma som författaren (APA 7), annars värdet.

    Bara när författarledet är just den utgivaren: är den en av flera
    författare är utgivaren inte densamma som författaren, och står kvar."""
    names = _split_names(raw_author)

    def norm(text):
        return " ".join(text.split()).casefold()

    if len(names) == 1 and norm(safe_latex_to_text(names[0])) == norm(value):
        return ""
    return value


_SUFFIX_ROMAN = re.compile(r"^[IVX]+$")
_SUFFIX_WORDS = ("Jr", "Jr.", "Sr", "Sr.", "II", "III", "IV")


def _is_suffix_word(text):
    """Sant för ett namnsuffix i kanonisk form: Jr, Jr., Sr, Sr., II, III, IV.

    Skiftlägeskänsligt: 'Ii' är ett japanskt efternamn, inte romerska siffran II."""
    return text.strip() in _SUFFIX_WORDS


def _parse_name(name):
    """Namn → (delar, suffix) enligt BibTeX:s namnregler (Kime2024biblatex320,
    avsnitt 2.2.1).

    Reglerna lägger allt efter första kommat i förnamnsdelen när suffixet
    skrivs sist ('Jane Doe, Jr' → förnamn 'Jr'), så ett avslutande kommalett
    suffix flyttas tillbaka till suffixdelen. Positionsräddningen är en
    tolkning av felskriven data, inte en BibTeX-regel: bara den slutna listan
    flyttas, och aldrig ett ord som är ensamt i sin del."""
    parts = parse_single_name_into_parts(name, strict=False)
    first = list(parts.first)
    last = list(parts.last)
    jr = list(parts.jr)

    def is_suffix(word):
        return _is_suffix_word(safe_latex_to_text(word))

    if not jr:
        head, sep, tail = name.rpartition(",")
        if sep and head.strip() and is_suffix(tail):
            sub = parse_single_name_into_parts(head, strict=False)
            # Bara när huvudet fortfarande är ett helt namn: 'Doe, Jr' är
            # 'Efternamn, Förnamn' enligt BibTeX, inte ett suffix.
            if sub.last and sub.first:
                parts, jr = sub, [tail.strip()]
                first, last = list(sub.first), list(sub.last)
    # 'Harrell, Frank E, Jr.': BibTeX läste förnamnet som jr och suffixet som förnamn
    if jr and first and is_suffix(first[-1]) and not any(is_suffix(w) for w in jr):
        first, jr = jr, [first[-1]]
    # 'Edwards, D. Brent Jr.': suffixet sist i förnamnsdelen, med ett ord kvar
    if not jr and len(first) > 1 and is_suffix(first[-1]):
        jr = [first.pop()]
    # 'Woods Jr., Robert H.': suffixet sist i efternamnsdelen, med ett ord kvar
    if not jr and len(last) > 1 and is_suffix(last[-1]):
        jr = [last.pop()]
    return dataclasses.replace(parts, first=first, last=last), jr


def _format_suffix(jr):
    """Suffix i APA-form: 'Jr.' och 'Sr.' med punkt, 'III' utan.

    Suffixet står efter initialerna, avskilt med komma (Alexander2026apasuffix:
    'Lastname, A. A., Jr.'). Källan visar bara förkortningen Jr.; romerska
    siffror skrivs utan punkt som i verket (APA2025elementslist: namnet skrivs
    exakt som i verket). Tom sträng utan suffix och None när jr-delen inte är
    en ren suffixlista: BibTeX:s jr-del kan vara ett förnamn, och då skrivs
    namnet som det står (som på basen)."""
    if not jr:
        return ""
    tokens = [safe_latex_to_text(t).strip() for t in jr]
    if not all(_is_suffix_word(t) for t in tokens):
        return None
    out = []
    for text in tokens:
        text = text.rstrip(".")
        if not _SUFFIX_ROMAN.match(text):
            text += "."
        out.append(text)
    return ", ".join(out)


def _initials(given):
    """Initialer för förnamnsorden: 'Jane Mary' → 'J. M.', 'Hans-Günter' → 'H.-G.'.

    Versaliseringen behålls från datan: författarens egen versalisering ska
    bevaras (APA2025elementslist, 'hooks, b.'), och bibber kan inte skilja
    författarens val från ett fel i datan. Ett klamrat förnamn är ett element
    men kan bära flera ord: 'Doe, {Jane Mary}' ska ge 'J. M.', inte 'J.'."""
    out = []
    for word in given:
        for token in safe_latex_to_text(word).split():
            # Bindestreckat förnamn: Hans-Günter → H.-G.
            sub = [g for g in token.split("-") if g]
            out.append("-".join(f"{g[0]}." for g in sub))
    return " ".join(i for i in out if i)


def _apa_truncate(names):
    """19 namn, '…' och det sista när listan har fler än 20 (APA 7).

    PurdueOWLndapa7authors ("MORE THAN TWENTY AUTHORS"): 19 namn, en ellips
    och det sista namnet. 'and others' kan redan ha trunkerat listan i
    .bib-filen (Kime2024biblatex320, avsnitt 2.2.1). Samma trunkering används
    av utskriften (_person_list) och av sorteringen, så att två verk med samma
    utskrivna författarled också har samma sorteringsnamn.
    """
    return names[:19] + ["..."] + [names[-1]] if len(names) > 20 else names


def _person_list(raw, given_first=False):
    """BibTeX-namnlista → APA-namn. Över 20 namn: 19, '...', sista.

    Namnen delas enligt BibTeX:s namnregler (Kime2024biblatex320, avsnitt
    2.2.1: given name, namnprefix/von, familjenamn och suffix): utan komma
    är sista ordet efternamnet och ord med liten begynnelsebokstav före det
    ('von', 'van der', 'de') hör till efternamnet; med komma är det
    'Efternamn, Förnamn' eller 'Efternamn, Jr, Förnamn'. Suffixet ställs
    efter initialerna, avskilt med komma (Alexander2026apasuffix). Ett helt
    klamrat namn är kollektivt och skrivs ut oförändrat. Nyckelordet 'and
    others' sist i listan trunkerar den (samma avsnitt) och skrivs som den
    lokaliserade strängen för et al., inte som en person."""
    raw_names, has_others = _name_list(raw)
    names = []
    for name in raw_names:
        if _is_literal_name(name):
            names.append(safe_latex_to_text(name).strip())
            continue
        parts, jr = _parse_name(name)
        suffix = _format_suffix(jr)
        if suffix is None:
            # En jr-del som inte är en känd suffixlista skrivs som den står,
            # som på basen: BibTeX:s jr-del kan vara ett förnamn.
            names.append(safe_latex_to_text(name).strip())
            continue
        last = " ".join(safe_latex_to_text(p).strip() for p in parts.von + parts.last)
        initials = _initials(parts.first)
        if not last:
            names.append(safe_latex_to_text(name).strip())
        elif given_first:
            formatted = f"{initials} {last}".strip()
            names.append(f"{formatted}, {suffix}" if suffix else formatted)
        elif initials:
            formatted = f"{last}, {initials}"
            names.append(f"{formatted}, {suffix}" if suffix else formatted)
        else:
            names.append(f"{last}, {suffix}" if suffix else last)
    if len(names) > 20:
        names = _apa_truncate(names)
    if has_others:
        names.append(_labels()["etal"])
    return names


def _join_names(names, given_first=False):
    """APA 7: 'A, B., & C, D.' (komma före & även vid två namn i
    efternamn-först-form); förnamn-först (kapitelredaktörer): 'A. B & C. D'
    vid två, 'A, B, & C' vid fler. En ellips ersätter &.

    et al. avslutar listan utan &: komma före et al. först när fler än två
    namn står före (biblatex-apa, apa.cbx, andothersdelim: `listcount>2`;
    Kime2023biblatexapa917)."""
    if not names:
        return "Unknown"
    etal = _labels()["etal"]
    if names[-1] == etal and len(names) > 1:
        lead = names[:-1]
        sep = " " if len(lead) <= 2 else ", "
        return ", ".join(lead) + sep + etal
    if len(names) == 1:
        return names[0]
    if names[-2] == "...":
        return ", ".join(names[:-1]) + " " + names[-1]
    if given_first and len(names) == 2:
        return f"{names[0]} & {names[1]}"
    return ", ".join(names[:-1]) + ", & " + names[-1]


def _thesis_label(entry, et):
    lab = _labels()
    typ = safe_latex_to_text(entry.get("type", "")).strip()
    if typ:
        key = THESIS_TYPE_KEYS.get(typ.lower().replace(" ", "").replace("'", ""))
        return lab[key] if key else typ[0].upper() + typ[1:]
    if et == "phdthesis":
        return lab["phd"]
    if et == "mastersthesis":
        return lab["master"]
    return lab["thesis"] if et == "thesis" else ""


_UNIVERSITY = re.compile(
    r"universit|högskola|hogskola|college|institute of technology|academy", re.IGNORECASE)
_UNIVERSITY_UNIT = re.compile(
    r"(fakultet|institution|department|faculty|school of|division|"
    r"avdelning|enhet|centre|center|the study|studies)", re.IGNORECASE)


def _thesis_institution(entry):
    """APA 7: lärosätet en gång. Fältet som ser ut som ett lärosäte vinner,
    annars institution före school före publisher."""
    cands = [safe_latex_to_text(entry.get(f, "")).strip()
             for f in ("institution", "school", "publisher")]
    cands = [c for c in cands if c]
    if not cands:
        return ""
    uni, unit = _UNIVERSITY, _UNIVERSITY_UNIT

    def is_place(seg):
        # Campus/ort efter kommat ("University of California, Berkeley"):
        # kort och bara versala ord. En enhet som "The Study of Religions" eller
        # "Pedagogiskt arbete" har gemena ord och släpps.
        words = seg.split()
        return (0 < len(words) <= 3 and not unit.search(seg)
                and all(w[0].isupper() for w in words))

    for c in cands:
        # Ett fält kan bära "Lärosäte, Enhet"; ta lärosätet och en ev. ort,
        # inte enheten. "Fakulteten för …" är en enhet, inte lärosätet.
        segs = [x.strip() for x in c.split(",") if x.strip()]
        for i, seg in enumerate(segs):
            if uni.search(seg) and not unit.match(seg):
                kept = [seg]
                for nxt in segs[i + 1:]:
                    if not is_place(nxt):
                        break
                    kept.append(nxt)
                return ", ".join(kept)
    return cands[0]


# Författningar (@legislation). APA 7 saknar regler för lagstiftning utanför USA;
# formen följer Lunds universitetsbiblioteks APA 7-guide "Svenska lagar och
# förordningar" (uppdaterad 2026-05-21, vyasa LUB2026apa7lagar):
#   SFS ÅÅÅÅ:Nummer. *Titel*. URL
# Beteckningen står i författarens plats, inget årtal i parentes, ingen
# utgivare eller ort. Lydelsen (`version`) är bibbers tillägg, som guiden inte
# behandlar; formuleringen följer riksdagen.se:s "Ändrad: t.o.m. SFS …".
LEGISLATION_TYPES = {"legislation", "law"}


def _sfs(raw, series):
    """'2010:800' eller 'SFS 2010:800' -> 'SFS 2010:800' (prefix ur `series`)."""
    raw = safe_latex_to_text(raw or "").strip()
    if not raw:
        return ""
    if re.match(r"^\d", raw):
        return f"{series} {raw}"
    return raw


def _statute(entry, addition=""):
    """Amerikansk lag: 'Civil Rights Act of 1964, 42 U.S.C. § 2000e (1964)', eller ''.

    Formen är Purdues (PurdueOWLndapa7legal: "Name of Act, Title # Source §
    Section # (Year). URL"), utan kursiv titel och utan upphov. Lagrummet står i
    `location`, som i biblatex-apa (Kime2023biblatexapa917). En ort i samma fält
    är inget lagrum; det måste ha en siffra. addition (översättning och
    beskrivning) står direkt efter titeln."""
    code = safe_latex_to_text(entry.get("location", "")).strip().rstrip(",")
    if entry.get("number", "").strip() or not re.search(r"\d", code):
        return ""
    code = re.sub(r"\bet seq\b", "*et seq*", code)
    year = entry.get("year", "").strip() or entry.get("date", "")[:4]
    title = _join_title(entry.get("title", ""), entry.get("subtitle", ""))
    return f"{title}{addition}, {code}" + (f" ({year})" if year else "")


def _legislation_parts(entry):
    """(beteckning, titel, lydelse) för en @legislation-post."""
    series = safe_latex_to_text(entry.get("series", "")).strip() or "SFS"
    number = safe_latex_to_text(entry.get("number", "")).strip()
    designation = _sfs(number, series)
    if not designation and entry.get("author"):
        designation = _join_names(_person_list(entry["author"]))
    title = _join_title(entry.get("title", ""), entry.get("subtitle", ""))
    # Riksdagens titel bär numret, sist ("Skollag (2010:800)") eller mitt i
    # ("Lag (2018:1197) om …"). Guiderna skriver titeln utan det, eftersom
    # numret redan står i en egen beteckning. Numret sist: LUB2026apa7lagar
    # ("SFS 1988:534. Djurskyddslag."). Numret mitt i: Uppsala
    # universitetsbiblioteks "Offentligt tryck" (UU2026apa7offentligt) skriver
    # "Lag om ackreditering och teknisk kontroll (SFS 2011:791)." för
    # Riksdagens titel "Lag (2011:791) om ackreditering och teknisk kontroll"
    # (data.riksdagen.se). Numret flyttas alltså ur titeln till en
    # SFS-beteckning. UU sätter beteckningen efter titeln, LUB före; bibber
    # följer LUB:s ordning. Bara exakt samma nummer tas bort.
    if number:
        bare = re.sub(r"^\D+\s*", "", number)
        title = re.sub(r"\s*\(" + re.escape(bare) + r"\)", "", title).strip()
    version = _sfs(entry.get("version", ""), series)
    return designation, title, version


def _author_lead(raw):
    """Författarledet som det skrivs ut, utan redaktörsmarkering och punkt.

    Delas av generate_apa och årssuffixets gruppnyckel, så att två poster
    grupperas exakt när deras författarled blir identiska i utskriften."""
    return _join_names(_person_list(raw))


# Fristående verk: kursiv titel, upplaga, utgivare (PurdueOWL2026apa7books;
# Normandale2025apa7 för uppslagsverk). Ett opublicerat manus har samma form,
# med lärosätet som källa (Auckland2026apa7unpublished, KIB2025apa7). Dess beskrivning,
# [Opublicerat manuskript], skrivs ut bara när den står i `titleaddon`:
# typen används också för annat, och då vore beskrivningen påhittad.
WHOLE_WORK_TYPES = {
    "book", "mvbook", "collection", "mvcollection", "proceedings", "mvproceedings",
    "reference", "mvreference", "booklet", "manual", "unpublished",
    "software", "dataset",
}


def _journal_part(entry, journal, translation=""):
    """'*Tidskrift*, *volym*(nummer)'; utan volym '*Tidskrift*, (nummer)'."""
    vol = entry.get("volume", "").strip()
    num = entry.get("number", "").strip() or entry.get("issue", "").strip()
    parts = [f"*{journal}*{translation}"] if journal else []
    if vol:
        parts.append(f"*{vol}*" + (f"({num})" if num else ""))
    elif num:
        parts.append(f"({num})")
    return ", ".join(parts)


def _same_people(a, b):
    """Samma personer oavsett namnform: 'Jane Doe' och 'Doe, Jane'. Hela namnen
    jämförs, inte initialerna: James och John Strachey är två personer."""
    def people(raw):
        names, others = _name_list(raw)
        return [_parse_name(n) for n in names], others
    return people(a) == people(b)


def _editor_label(entry, count, suffix=""):
    """'Red.', eller '' när `editortype` säger att personen har en annan roll
    (compiler, translator …; Kime2024biblatex320). Rollen gissas aldrig."""
    if entry.get("editortype", "").strip().lower() not in ("", "editor"):
        return ""
    return _labels()[("ed1" if count == 1 else "edn") + suffix]


def _contributors(entry):
    """Redaktör och översättare i parentes efter titeln, utan parentestecknen.

    'T. Kubo & A. Yuyama, Trans.' gäller alla verkstyper (UU2026apa7translations,
    UU2026apa7oversatta: "samma sätt oavsett publikationstyp"). Redaktören står
    här bara för ett fristående verk som också har en författare
    (PurdueOWL2026apa7books, "Edited book with an author or authors"); annars
    står redaktören på författarplatsen eller i "I …"-ledet. Olika roller
    skiljs åt med semikolon (USC2026apa7books: "T. Translator, Trans.;
    N. Narrator, Narr.")."""
    lab = _labels()

    def names(raw):
        return _join_names(_person_list(raw, given_first=True), given_first=True)

    author = entry.get("author", "").strip()
    editor = entry.get("editor", "").strip()
    translator = entry.get("translator", "").strip()
    count = len(_split_names(editor))
    if (entry.get("entrytype", "").lower() not in WHOLE_WORK_TYPES or not author
            or _same_people(editor, author) or not _editor_label(entry, count)):
        editor = ""
    if editor and _same_people(editor, translator):
        return f"{names(editor)}, {_editor_label(entry, count, '_trans')}"
    parts = []
    if editor:
        parts.append(f"{names(editor)}, {_editor_label(entry, count)}")
    if translator:
        parts.append(f"{names(translator)}, {lab['trans']}")
    return "; ".join(parts)


def _title_paren(*parts):
    """' (a; b)' av de delar som finns: 'övers.; 3 uppl.' (KIB2025apa7)."""
    parts = [p for p in parts if p]
    return f" ({'; '.join(parts)})" if parts else ""


def _version(entry, title):
    """'Version 4.2.0' för programvara, manualer och dataset
    (UU2026apa7programvara, LUB2026apa7mjukvara, KIB2025apa7). Andra typer har
    ingen sådan regel: ett preprints versionsnummer skrivs inte ut. För dataset
    anges versionen från och med den andra (KIB2025apa7). En version som redan
    står i titeln upprepas inte; den ska då stå som ett eget ord, så att '2' inte
    hittas i 'ggplot2' eller 'v2beta'."""
    version = safe_latex_to_text(entry.get("version", "")).strip()
    version = re.sub(r"^(?:version\s+|ver\.\s*|v(?:er)?\.?\s*(?=\d))", "", version, flags=re.IGNORECASE)
    if entry.get("entrytype", "").lower() == "dataset" and re.fullmatch(r"1(\.0)*", version):
        return ""
    stated = rf"(?<![\w.-])(?:v\.?)?{re.escape(version)}(?![\w-]|\.\w)"
    if not version or re.search(stated, title, re.IGNORECASE):
        return ""
    return f"Version {version}"


def _record_number(entry):
    """'Dnr 41-2012:2569' när `number` är ett diarienummer: det står i parentes
    efter titeln (LUB2026apa7ovrigt). Andra nummer skrivs inte ut, eftersom
    posten inte säger vad de är."""
    number = safe_latex_to_text(entry.get("number", "")).strip()
    return number if re.match(r"dnr\b", number, re.IGNORECASE) else ""


def _event(entry):
    """' Konferens, Plats.' för ett bidrag som inte är publicerat i en volym
    (UU2026apa7konferens; PurdueOWLndapa7nonprint). `location` är utgivningsort
    och används inte som plats."""
    event = _join_title(entry.get("eventtitle", ""), entry.get("eventsubtitle", ""))
    venue = safe_latex_to_text(entry.get("venue", "")).strip()
    return f" {', '.join(x for x in (event, venue) if x)}." if event else ""


def _original_year(entry, yr):
    """'(Originalarbete publicerat 2000).' när origdate skiljer sig från året.
    Står sist, efter länken (UU2026apa7oversatta, UU2026apa7translations)."""
    raw = (entry.get("origdate", "") or entry.get("origyear", "")).strip()
    # '1850~', '1850?' och '1850%' är osäkra år (Kime2024biblatex320). LaTeX-
    # avkodningen tar bort tecknet, så värdet skrivs som det står.
    orig = raw if re.search(r"\d[~?%]", raw) else safe_latex_to_text(raw).strip()
    orig = re.sub(r"^(\d{4})-\d{2}(-\d{2})?$", r"\1", orig)
    if not orig or orig == yr:
        return ""
    return f" ({_labels()['original'].format(year=orig)})."


def generate_apa(entry, key=None, year_suffix=""):
    """
    APA 7-formatering (svenska eller engelska efter LANGUAGE).
      - Upp till 20 författare/redaktörer, därefter '...' och sista namnet.
      - @book med 'editor' när 'author' saknas: 'Efternamn, F. (Red.).'
      - Utan författare och redaktör (i kapitel: utan författare): titeln på
        författarplatsen, 'Titel. (År).', med titelns egen kursiv eller raka form.
      - title + subtitle med kolon och versal efter kolon; titleaddon i hakparentes
        efter titeln (efter upplagan för böcker).
      - Översättare: *Titel* (F. Efternamn, övers.; uppl.). Originalåret sist.
      - Tidskrift: *Tidskrift*, *volym*(nummer), sidor. Utan volym: *Tidskrift*, (nummer).
      - Helt nummer (@periodical): Numrets titel [Tidskriftsnummer]. *Tidskrift*, *volym*(nummer).
      - Kapitel: I F. Efternamn (Red.), *Bok* (uppl., s. x–y). Förlag.
      - Avhandling: *Titel* [Doktorsavhandling, Lärosäte]. Fältet `type` styr etiketten.
      - Utgivningsort utelämnas (APA 7), liksom utgivare som är samma som författaren.
      - Författning (@legislation): SFS 2010:800. *Skollag* [ändrad t.o.m. SFS …]. URL
      - title_translation_<språk> för utskriftens språk i hakparentes direkt efter titeln.
      - DOI som https://doi.org/…, annars URL, sist.
    """
    if DEBUG_MODE:
        for fname, val in entry.items():
            print(f"[DEBUG] {fname} : {val}", file=sys.stderr)
    lab = _labels()

    # 1) Författare, eller redaktörer om författare saknas
    # I ett kapitel är `editor` bokens redaktör, inte kapitlets upphovsman:
    # ett kapitel utan författare får titeln på författarplatsen och
    # redaktören i "I …"-ledet (LUB2026apa7nolistedauthor s. 1: Karyotype.
    # (2015). In M. Allaby (Ed.), *A dictionary of ecology* …).
    is_chapter = entry.get("entrytype", "").lower() in ("incollection", "inbook")
    if is_chapter:
        raw_author = entry.get("author", "")
    else:
        raw_author = entry.get("author", "") or entry.get("editor", "")
    is_editor = bool(raw_author and not entry.get("author") and entry.get("editor"))
    # Utan författare och redaktör flyttas titeln till författarplatsen
    # (APA 7; PurdueOWLndapa7authors, avsnittet "Unknown author", s. 4;
    # LUB2026apa7nolistedauthor s. 1; biblatex-apa:s author/editor-makro gör
    # detsamma). Utan titel finns inget att flytta, och "Unknown" står kvar.
    anonymous = not raw_author and bool(_work_title(entry))
    authors_str = _author_lead(raw_author) if raw_author else _join_names([])
    if is_editor:
        role = _editor_label(entry, len(_split_names(raw_author)))
        authors_str += f" ({role})" if role else ""
    if not authors_str.endswith("."):
        # APA: punkt efter författarledet även för organisationer ("Skolverket.")
        authors_str += "."

    # 2) År
    yr = entry.get("year", "") or entry.get("date", "")[:4] or lab["no_date"]
    original = _original_year(entry, yr)
    # Årssuffix (a, b, …) sätts av anroparen när flera verk delar författare
    # och år (PurdueOWLndapa7authors s. 5). Utan år (n.d.) ges inget suffix.
    if year_suffix and yr != lab["no_date"]:
        yr += year_suffix

    # 3) Titel
    title = _work_title(entry) or "Untitled"
    addon = _titleaddon(entry)
    tr = _translation(entry, key)
    contributors = _contributors(entry)
    # Titelns tillägg i de grenar som inte har någon egen parentes.
    after_title = tr + _title_paren(contributors) + addon

    pp = _pages(entry.get("pages", ""))
    edition = _edition(entry.get("edition", ""))
    # Utgivaren gäller hela verket: i ett kapitel är det redaktören, inte
    # kapitlets författare, som står som verkets upphovsman.
    work_author = (entry.get("editor") or raw_author) if is_chapter else raw_author
    pub = _unless_author(safe_latex_to_text(entry.get("publisher", "")).strip(), work_author)

    # 4) Länk
    doi = entry.get("doi", "").strip()
    url = entry.get("url", "").strip()
    if doi:
        if not doi.startswith("http"):
            doi = "https://doi.org/" + doi
        link = doi
    else:
        link = url
    urldate = entry.get("urldate", "").strip()

    et = entry.get("entrytype", "").lower()
    # `note` och `annotate` skrivs aldrig ut: fälten rymmer arbetsnoter, och ingen
    # APA-guide har någon plats för fritext sist i referensen. En beskrivning
    # står inom hakparentes efter titeln (Mentur2026apa7title), i `titleaddon`.

    if et in LEGISLATION_TYPES:
        statute = _statute(entry, tr + addon)
        if statute:
            body = statute if statute.endswith(".") else statute + "."
            return _tidy_space(f"{body} {link}") if link else _tidy_space(body)
        designation, ltitle, version = _legislation_parts(entry)
        body = f"{designation}. " if designation else ""
        body += f"*{ltitle or title}*{tr}{addon}"
        if version:
            body += " [" + lab["amended"].format(version=version) + "]"
        body = _tidy(body + ".")
        return _tidy_space(f"{body} {link}") if link else _tidy_space(body)

    # Titelledet (titeln med översättning, upplaga, beskrivning m.m.) skrivs
    # först i `body`; title_end markerar var det slutar, så att det kan flyttas
    # till författarplatsen när verket saknar både författare och redaktör.
    body = ""
    title_end = 0

    # ===== Avhandlingar =====
    # En @misc räknas som avhandling bara när fältet `type` ger en etikett;
    # annars är det t.ex. en lärarhandledning med institution och förlag.
    thesis_types = ("phdthesis", "mastersthesis", "thesis")
    misc_thesis = (et == "misc" and bool(entry.get("institution") or entry.get("school"))
                   and not entry.get("journal") and not entry.get("journaltitle")
                   and bool(entry.get("type", "").strip()))
    if et in thesis_types or misc_thesis:
        label = _thesis_label(entry, et)
        inst = _thesis_institution(entry)
        bracket = ", ".join(x for x in (label, inst) if x)
        if bracket:
            body += f"*{title}*{after_title} [{bracket}]."
        else:
            body += f"*{title}*{after_title}."
        out = _tidy(_place_author(body, len(body), authors_str, yr, anonymous))
        return (f"{out} {link}" if link else out) + original

    if et in ("incollection", "inbook"):
        raw_ed = entry.get("editor", "")
        bk = _join_title(entry.get("booktitle", ""), entry.get("booksubtitle", ""))
        body += f"{title}{after_title}. "
        title_end = len(body)
        if bk:
            body += f"{lab['in']} "
            if raw_ed and not _same_people(raw_ed, raw_author):
                eds = _person_list(raw_ed, given_first=True)
                role = _editor_label(entry, len(_split_names(raw_ed)))
                body += f"{_join_names(eds, given_first=True)}{f' ({role})' if role else ''}, "
            body += f"*{bk}*"
            paren = [x for x in (edition, f"{_page_label(pp)} {pp}" if pp else "") if x]
            if paren:
                body += f" ({', '.join(paren)})"
            body += "."
        elif pp:
            body += f"{_page_label(pp)} {pp}."
        if pub:
            body += f" {pub}."
    elif et == "article":
        body += f"{title}{after_title}. "
        title_end = len(body)
        j = safe_latex_to_text(entry.get("journaltitle", entry.get("journal", ""))).strip()
        if j:
            body += _journal_part(entry, j)
            if pp:
                body += f", {pp}"
            body += "."
        elif pp:
            body += f"{pp}."
    elif et == "periodical":
        # Hela numret: 'Redaktör (Red.). (År). Numrets titel [Beteckning].
        # *Tidskrift*, *volym*(nummer).' Titeln är rak och utgivaren utelämnas,
        # som för en artikel (Radboud2026apa7journals; HV2026apa7artiklar).
        # titleaddon ersätter beteckningen när posten har en egen.
        # title_translation_<språk> översätter `title`, här tidskriftens namn.
        journal = _join_title(entry.get("title", ""), entry.get("subtitle", ""))
        issue = addon or lab["issue"]
        source = _journal_part(entry, journal, tr)
        if title != journal:
            body += f"{title}{issue}. "
        elif issue:
            # Beteckningen står på titelns plats (HV2026apa7artiklar) och
            # flyttas som en titel när redaktör saknas (PurdueOWLndapa7authors,
            # "Unknown author").
            body += f"{issue.strip()}. "
        title_end = len(body)
        if source:
            body += f"{source}."
        title_end = title_end or len(body)
    elif et in WHOLE_WORK_TYPES:
        version = _version(entry, title) if et in ("software", "dataset", "manual") else ""
        body += (f"*{title}*{tr}{_title_paren(contributors, edition, version)}"
                 f"{addon or lab.get(et, '')}.")
        title_end = len(body)
        if et == "unpublished":
            body += _event(entry)
        if et == "book":
            names = [pub]
        else:
            org = entry.get("organization", "") or entry.get("institution", "")
            names = [_unless_author(safe_latex_to_text(org).strip(), work_author), pub]
        for name in dict.fromkeys(filter(None, names)):
            body += f" {name}."
        if pp and et != "book":
            body += f" {_page_label(pp)} {pp}."
    elif et in REPORT_TYPES:
        paren, desc = _report_designation(entry)
        body += f"*{title}*{tr}{_title_paren(contributors, paren)}{addon}"
        if desc:
            body += f" [{desc}]"
        body += "."
        title_end = len(body)
        inst = _unless_author(
            safe_latex_to_text(entry.get("institution", "")).strip(), raw_author)
        # Utgivaren: institution (biblatex fält för rapporter) och/eller
        # publisher, utan dubbletter och inte om den är författaren.
        names = []
        for name in (inst, pub):
            if name and name not in names:
                names.append(name)
        if names:
            body += " " + ". ".join(names) + "."
        # Sidantalet stod med före den egna rapportgrenen och får stå kvar.
        if pp:
            body += f" {_page_label(pp)} {pp}."
    elif et == "inproceedings":
        bk = _join_title(entry.get("booktitle", ""), entry.get("booksubtitle", ""))
        howp = safe_latex_to_text(entry.get("howpublished", "")).strip()
        body += f"{title}{after_title}."
        title_end = len(body)
        if bk:
            body += f" {lab['in']} *{bk}*"
            if pp:
                body += f" ({_page_label(pp)} {pp})"
            body += "."
        if howp:
            body += f" {howp}."
        if pub:
            body += f" {pub}."
    elif et in ("misc", "online", "electronic", "www"):
        body += f"*{title}*{tr}{_title_paren(contributors, _record_number(entry))}{addon}."
        title_end = len(body)
        body += _event(entry)
        inst = _unless_author(
            safe_latex_to_text(entry.get("institution", entry.get("organization", ""))).strip(),
            raw_author)
        series = safe_latex_to_text(entry.get("series", "")).strip()
        if inst:
            body += f" {inst}."
        if series:
            body += f" {series}."
        if pub and pub != inst:
            body += f" {pub}."
        if pp:
            body += f" {_page_label(pp)} {pp}."
    else:
        body += f"{title}{after_title}."
        title_end = len(body)
        if pub:
            body += f" {pub}."
        if pp:
            body += f" {_page_label(pp)} {pp}."

    body = _place_author(body, title_end, authors_str, yr, anonymous)
    # Bara originalåret står efter länken
    body = _tidy(body)
    if link:
        return _tidy_space(f"{body} {link}{original}")
    if urldate and url:
        return _tidy_space(f"{body} " + lab["retrieved"].format(date=urldate, url=url) + original)
    return _tidy_space(body + original)


def _place_author(body, title_end, authors_str, yr, anonymous):
    """Sätter ihop författarled, år och resten av referensen.

    Med författare: 'Författare. (År). Titel. Resten.' Utan (anonymous): titelledet
    body[:title_end] tar författarens plats och följs av året, 'Titel. (År). Resten.'
    Titelledet behåller sin form, så en boktitel förblir kursiv och en
    artikel- eller kapiteltitel rak, och upplagan står kvar efter titeln före
    året (PurdueOWLndapa7authors s. 4: *Merriam-Webster's collegiate
    dictionary* (11th ed.). (2003).; LUB2026apa7nolistedauthor s. 1:
    Karyotype. (2015). In M. Allaby (Ed.), ...). En översatt titel ingår i
    titelledet och skrivs därför bara en gång.
    """
    if not anonymous:
        return f"{authors_str} ({yr}). {body}"
    head = body[:title_end].rstrip()
    tail = body[title_end:].lstrip()
    if not head.endswith("."):
        head += "."
    return f"{head} ({yr}). {tail}"


def _tidy_space(text):
    return " ".join(text.split())


def generate_bib_entry(key, entry):
    """
    Genererar BibTeX-entry som sträng.

    Args:
        key: Citation key (t.ex. 'niemi2024')
        entry: Dict med BibTeX-fält

    Returns:
        BibTeX-formaterad sträng
    """
    entrytype = entry.get('entrytype', 'misc')
    lines = [f"@{entrytype}{{{key},"]

    # Ordning på fält som är vanlig i BibTeX
    field_order = ['author', 'editor', 'title', 'booktitle', 'journal', 'journaltitle',
                   'year', 'date', 'volume', 'number', 'pages', 'publisher', 'location',
                   'address', 'institution', 'school', 'doi', 'url', 'note', 'annotate']

    # Lägg först till fält i preferred order
    added_fields = set()
    for field in field_order:
        if field in entry and field != 'entrytype':
            value = entry[field]
            if value:
                lines.append(f"  {field} = {{{value}}},")
                added_fields.add(field)

    # Lägg till övriga fält
    for field, value in entry.items():
        if field != 'entrytype' and field not in added_fields and value:
            lines.append(f"  {field} = {{{value}}},")

    lines.append("}")
    return "\n".join(lines)


# Fält som beskriver filen eller posten i biblioteket, inte verket.
_CSL_SKIP = {
    "crossref", "xref", "ids", "file", "abstract", "keywords", "comment", "owner",
    "timestamp", "annote", "annotation", "address", "location",
}


# Poster som stilen skulle ge en felaktig form: CSL:en sätter all lagstiftning
# som amerikansk ("Pub. L. No. 2010:800", en beteckning som inte finns), och ett
# helt tidskriftsnummer får tidskriftens namn två gånger (#21).
_CSL_UNSUPPORTED = {"legislation", "law", "periodical"}


def _csl_thesis_institution(entry):
    """'Enhet, Lärosäte' för en avhandling. Fältet som anger båda vinner;
    enheten ställs före lärosätet, som i Chicago ("PhD thesis, Department of
    X, University of Y"). Ingenting läggs till som inte står i posten."""
    for field in ("institution", "school", "publisher"):
        value = safe_latex_to_text(entry.get(field, "")).strip()
        uni = _thesis_institution({field: value})
        if value and uni and uni != value and uni in value:
            unit = value.replace(uni, "", 1).strip(" ,")
            return f"{unit}, {uni}" if unit else uni
    # Enhet och lärosäte i var sitt fält. publisher räknas inte: det kan vara
    # ett förlag.
    uni = _thesis_institution(entry)
    for field in ("institution", "school"):
        value = safe_latex_to_text(entry.get(field, "")).strip()
        if value != uni and _UNIVERSITY_UNIT.search(value) and not _UNIVERSITY.search(value):
            return f"{value}, {uni}"
    return uni


def _csl_record(key, entry):
    """Posten som biblatex-källtext för CSL-stilarna (bibber_csl).

    pandoc läser fälten, så här rättas bara det som annars blir fel i utdata:
    förlag som delas vid "and", DOI med URL-prefix, avhandlingens lärosäte."""
    rec = {f: str(v) for f, v in entry.items()
           if f not in _CSL_SKIP and not f.startswith(("bdsk-", "title_translation_"))}
    for field, value in rec.items():
        if field in ("url", "doi"):
            rec[field] = re.sub(r"\\([&%$#_{}~])", r"\1", value).strip()
        else:
            rec[field] = _escape_percent(value)
    if rec.get("pages"):
        rec["pages"] = _pages(rec["pages"]).replace("—", "–")
    parent = (_find_entry(entry.get("crossref", "").strip("{} ")) or (None, {}))[1]
    if not rec.get("langid") and parent.get("langid"):
        rec["langid"] = parent["langid"]
    # Volymens nummer i serien ärvs inte till bibbers poster (APA skriver det
    # inte), men hör till serien här: "Religious Diversity … in Europe 46".
    if (entry.get("entrytype", "").lower() in CROSSREF_CONTAINED_TYPES
            and not rec.get("number") and parent.get("number")
            and rec.get("series") == parent.get("series")):
        rec["number"] = parent["number"]
    if rec.get("doi"):
        rec["doi"] = re.sub(r"^\s*(https?://)?(dx\.)?doi\.org/", "", rec["doi"])
    et = rec.get("entrytype", "").lower()
    if et in ("phdthesis", "mastersthesis", "thesis"):
        typ = THESIS_TYPE_KEYS.get(
            rec.get("type", "" if et == "thesis" else et).lower().replace(" ", "").replace("'", ""))
        label = "PhD thesis" if typ == "phd" else APA_LABELS["en"].get(typ) or rec.get("type") or "Thesis"
        institution = _csl_thesis_institution(entry)
        for field in ("school", "publisher", "series", "number"):
            rec.pop(field, None)
        rec.update(entrytype="thesis", type=label, institution=bibber_csl.escape(institution))
    # Klamrarna håller ihop namnet: "Faber and Faber" är ett förlag, inte två. Ett
    # konferensnamn behåller sina versaler nedan ("The Scottish Experience").
    for field in ("publisher", "institution", "organization"):
        if rec.get(field):
            rec[field] = "{" + rec[field] + "}"
    # Ett inledande gement ord lämnas utanför, så att stilen kan ge det versal.
    if rec.get("eventtitle"):
        first, rest = re.match(r"((?:[^\W\d_A-ZÅÄÖ]\w*\s+)?)(.*)", rec["eventtitle"].strip(), re.DOTALL).groups()
        rec["eventtitle"] = first + "{" + rest + "}"
    # "Released May 3" (CMOS18 14.169): utan månad blir ordet ensamt kvar.
    if et == "software" and not rec.get("pubstate"):
        month = _month_number(rec.get("month", "")) if rec.get("year") and not rec.get("date") else None
        if month:
            rec["month"] = str(month)
        if month or re.match(r"\s*\d{4}-(0[1-9]|1[0-2]|2[1-4])", rec.get("date", "")):
            rec["pubstate"] = "released"
    # langid gäller texten, inte boken den står i. I en engelsk post sätter
    # pandoc rubrikversal på alla titlar, så en bok på annat språk klamras och
    # behåller sin titel som den är. En post på annat språk lämnas orörd.
    if _csl_english(rec):
        english = ["title", "subtitle"]
        book = ["booktitle", "booksubtitle"]
        if _csl_english(parent):
            english += book
        else:
            rec.update({f: "{" + rec[f] + "}" for f in book if rec.get(f)})
        rec.update({f: bibber_csl.headline(rec[f]) for f in english if rec.get(f)})
    # Ett tidskriftsnamn som redan har versaler inne i namnet behåller dem
    # ("Zeitschrift für Pädagogik und Theologie").
    for field in ("journaltitle", "journal"):
        if re.search(r"\s\W*[A-ZÅÄÖ]", rec.get(field, "")):
            rec[field] = "{" + rec[field] + "}"
    translation = _translation(entry, key, lang="en")
    if translation:
        # Klamrarna skyddar översättningens egna versaler.
        field = "subtitle" if rec.get("subtitle") else "title"
        rec[field] = rec.get(field, "") + " {" + bibber_csl.escape(translation.strip()) + "}"
    return rec


def _csl_records(found):
    unsupported = [k for k, e in found if e.get("entrytype", "").lower() in _CSL_UNSUPPORTED]
    if unsupported:
        raise bibber_csl.CslError(_msg(
            "posttypen saknar belagd form i stilen: ",
            "the style has no sourced form for this entry type: ") + ", ".join(unsupported))
    return {key: _csl_record(key, entry) for key, entry in found}


def _csl_english(rec):
    lang = rec.get("langid", "").strip().lower()
    return not lang or lang.startswith("en") or lang in ("american", "british")


def _csl_warnings(records):
    """Det datat saknar sägs på stderr; ingenting fylls i."""
    no_lang = [k for k, r in records.items() if not r.get("langid", "").strip()]
    no_pages = [k for k, r in records.items() if not r.get("pages")
                and r.get("entrytype", "").lower() in CROSSREF_CONTAINED_TYPES]
    if no_lang:
        print(_msg("langid saknas; titeln får engelska rubrikversaler: ",
                   "No langid; the title gets English headline capitals: ")
              + ", ".join(no_lang), file=sys.stderr)
    if no_pages:
        print(_msg("Kapitel utan sidor i posten: ", "Chapters without pages in the entry: ")
              + ", ".join(no_pages), file=sys.stderr)


def _render_csl(found, style):
    """{nyckel: referens} i stilens ordning; det datat saknar sägs på stderr."""
    records = _csl_records(found)
    _csl_warnings(records)
    return bibber_csl.render(records, style)


def render_list(found, output_format):
    """Referenserna för en lista av (nyckel, entry), färdiga att skriva ut.

    APA och bib behåller ordningen i found. En CSL-stil sorterar listan själv,
    eftersom årssuffixen följer sorteringen."""
    if output_format in bibber_csl.STYLES:
        return list(_render_csl(found, output_format).values())
    # Årssuffix bara för APA-utskrift; bib-utdraget är oförändrat.
    suffixes = year_suffixes(found) if output_format != "bib" else {}
    return [get_output(key, entry, output_format, suffixes.get(key, ""))
            for key, entry in found]


def get_output(key, entry, output_format, year_suffix=""):
    """
    Returnerar referens i önskat format.

    Args:
        key: Citation key
        entry: BibTeX-entry dict
        output_format: 'bib' eller en stil i STYLES

    Returns:
        Formaterad sträng
    """
    if output_format == "bib":
        return generate_bib_entry(key, entry)
    if output_format in bibber_csl.STYLES:
        return bibber_csl.render(_csl_records([(key, entry)]), output_format)[key]
    return generate_apa(entry, key, year_suffix)


def _find_entry(citation_key):
    """Slår upp (nyckel, entry) för en citation key, eller None.

    Nyckeln matchas utan hänsyn till versaler; i andra hand mot alias i
    fältet ids (biblatex: "An entry may be cited by any of its aliases",
    Kime2024biblatex320 s. 30). Så fortsätter en gammal nyckel, t.ex. en
    sammanslagen språkdubblett, att fungera.
    """
    # En post utan ids har annars det tomma aliaset, som en tom nyckel träffar.
    if not bib_data or not citation_key:
        return None
    key_lower = citation_key.lower()
    for key, entry in bib_data.items():
        if key.lower() == key_lower:
            return key, entry
    for key, entry in bib_data.items():
        aliases = [a.strip().lower() for a in entry.get("ids", "").split(",")]
        if key_lower in aliases:
            return key, entry
    return None


def _suffix_letters(n):
    """Löpande bokstavsföljd a, b, …, z, aa, ab, … (n räknas från 0)."""
    out = ""
    n += 1
    while n:
        n, r = divmod(n - 1, 26)
        out = chr(97 + r) + out
    return out


def _suffix_group_key(entry):
    """Grupp för årssuffix: (författaridentitet, år), eller None.

    Identiteten är den gemensamma (_author_identity): samma post räknas som
    "samma författare" i sorteringen och i suffixen, så en post från en annan
    grupp kan aldrig hamna mellan 2020a och 2020b.
    Verk av samma författare, eller samma grupp av författare i samma
    ordning, med samma år får suffix (PurdueOWLndapa7authors s. 5, "Two or
    more works by the same author in the same year"; LUB2026apa7anotherlanguage
    visar Ljungberg (2002a) och (2002b)). Verk utan upphovsman, och verk utan
    år (n.d.), grupperas inte: för n.d.-a står ingen regel i de APA-guider
    biblioteket har.
    """
    identity = _author_identity(entry)
    yr = _entry_year(entry).strip()
    if identity is None or not yr:
        return None
    return (identity, yr)


# BibTeX-månader: siffra, tremånadersmakro (jan, feb, mar, …) eller fullt
# engelskt namn. Nyckeln är skiftlägesokänslig genom _month_number.
_MONTH_NUMBERS = {
    "jan": 1, "january": 1,
    "feb": 2, "february": 2,
    "mar": 3, "march": 3,
    "apr": 4, "april": 4,
    "may": 5,
    "jun": 6, "june": 6,
    "jul": 7, "july": 7,
    "aug": 8, "august": 8,
    "sep": 9, "sept": 9, "september": 9,
    "oct": 10, "october": 10,
    "nov": 11, "november": 11,
    "dec": 12, "december": 12,
}


def _month_number(raw):
    """Månadsnummer 1–12 för ett BibTeX-fält `month`, eller None.

    Accepterar siffra (1–12, även 03), BibTeX-makro och fullt engelskt
    namn, skiftlägesokänsligt. Annat (tomt, 0, 13, okänt ord) ger None:
    posten behandlas då som "bara år", som för ett datum utan månad.
    """
    text = str(raw or "").strip().strip("{}").strip().strip('"').strip()
    text = text.casefold().rstrip(".")
    if text.isdigit():
        number = int(text)
        return number if 1 <= number <= 12 else None
    return _MONTH_NUMBERS.get(text)


def _suffix_title_key(title):
    """Titelns sorteringsidentitet inom en grupp, utan inledande artikel.

    Vid samma författare och datum alfabetiseras verken efter titel, och
    där ignoreras "a", "an" och "the" i början av titeln
    (McAdoo2022apaalphabetize, APA Style-bloggen 2022-02-22: "ignore
    "a," "an," or "the" at the start of either title"). Bara
    sorteringsidentiteten ändras; utskriften är oförändrad. Artikeln ska
    vara ett helt ord följt av blanksteg, skiftlägesokänsligt: "Another"
    behålls, och en titel som bara är "The" står kvar ("the") i stället
    för att bli tom.
    """
    key = title.casefold().lstrip()
    return re.sub(r"^(?:an|a|the)\s+", "", key, count=1)


def _title_sort_key(title):
    """Titelns sorteringsform: inledande a/an/the bort (McAdoo2022apaalphabetize)
    och språkkollation (_sort_text).

    Ett ställe för alla titeljämförelser: referenslistans ordning,
    årssuffixens bokstäver (också i -k-listor) och titeln på
    författarplatsen för verk utan upphovsman.
    """
    return _sort_text(_suffix_title_key(title))


def _suffix_sort_key(entry):
    """Ordning inom en grupp: mer specifikt datum, sedan titel.

    Verk med bara år först, sedan efter datum kronologiskt; vid samma datum
    alfabetiskt efter titel (PurdueOWLndapa7authors s. 5), utan inledande
    "a"/"an"/"the" i titeln (McAdoo2022apaalphabetize). Verk i en serie
    ska ordnas efter platsen i serien; det fältet finns inte i biblatex-
    posterna här, så titeln avgör (delnumret står i titeln).

    En BibTeX-post utan biblatex-`date` kan ändå ha ett datum: `year` och
    `month` för sig. Månaden normaliseras in i datumnyckeln (2020 + 3 blir
    2020-03), så `month = {3}`, `month = mar` och `date = {2020-03}` ger
    samma nyckel och ordnas kronologiskt, inte alfabetiskt efter titel.
    Står det ett mer specifikt `date` vinner det; `month` läses bara när
    `date` saknas eller bara anger året.
    """
    date = (entry.get("date", "") or "").strip()
    specific = date if len(date) > 4 else ""
    if not specific:
        month = _month_number(entry.get("month", ""))
        if month is not None:
            year = (entry.get("year", "") or date[:4]).strip()
            if year:
                specific = f"{year}-{month:02d}"
    title = _work_title(entry)
    title = safe_latex_to_text(title).replace("{", "").replace("}", "")
    return (bool(specific), specific, _title_sort_key(title))


def year_suffixes(found):
    """Beräknar årssuffix för de poster som skrivs ut i ett anrop.

    Args:
        found: lista med (nyckel, entry) i utskriftsordning

    Returns:
        dict nyckel -> suffix ('a', 'b', …). Poster som är ensamma i sin
        grupp saknas i resultatet. Samma post två gånger räknas en gång.
    """
    groups = {}
    seen = set()
    for key, entry in found:
        if key in seen:
            continue
        seen.add(key)
        gk = _suffix_group_key(entry)
        if gk is not None:
            groups.setdefault(gk, []).append((key, entry))
    result = {}
    for members in groups.values():
        if len(members) < 2:
            continue
        members.sort(key=lambda m: _suffix_sort_key(m[1]))
        for i, (key, _entry) in enumerate(members):
            result[key] = _suffix_letters(i)
    return result


# Svensk kollation efter CLDR2026collationsv
# (https://www.unicode.org/cldr/charts/latest/collation/sv.html):
# å ä æ ę ö ø ő œ ô står efter z, i den ordningen, och ü och ű hör till
# y-gruppen, đ och ð till d, þ till t. Diagrammet visar inte styrkeskillnader,
# så bara ordningen avbildas. ł nämns inte i diagrammet och behandlas som i en
# (ovikt). Märket \u007f sorterar efter alla vanliga tecken, så "märke +
# siffra" ger sidans ordning utan att krocka med någon bokstav.
_SV_AFTER_Z = {"å": 0, "ä": 1, "æ": 2, "ę": 3, "ö": 4, "ø": 5, "ő": 6, "œ": 7, "ô": 8}
_SV_TO_BASE = {"ü": "y", "ű": "y", "đ": "d", "ð": "d", "þ": "t"}
_SV_MARK = "\u007f"

# UTS2026uca: æ sorteras som ae ("the basis for establishing a primary
# equivalence between "æ" and the sequence "ae"", avsnitt 3.3.2), œ som oe
# (tabell 4, expansions: "OE < Œ < OF") och ø som ett accentuerat o ("in the
# majority of Latin languages, ø sorts as an accented variant of o", avsnitt 1).
# ł, đ och þ lämnas ovikta: UTS #10 nämner dem inte, och NFKD delar dem inte.
_EN_FOLD = {"ø": "o", "æ": "ae", "œ": "oe"}


def _sort_text(text):
    """Sorteringstext enligt --lang.

    en: diakriterna viks bort (UTS2026uca, UTS #10 avsnitt 1.1: accenter
    ignoreras när basbokstäverna skiljer sig), och æ/œ/ø skrivs som ae/oe/o.
    sv: å ä æ ö ø œ efter z i den ordningen och ü som y, resten som en
    (CLDR2026collationsv, se _SV_AFTER_Z).

    Texten normaliseras till NFC först: "Å" (NFC) och "A" + ring (NFD) är
    samma tecken, och utan normaliseringen träffar bara den sammansatta formen
    _SV_AFTER_Z (Unicode kanoniskt ekvivalenta sekvenser).
    """
    text = unicodedata.normalize("NFC", text.casefold())
    if LANGUAGE == "sv":
        text = "".join(_SV_TO_BASE.get(c, c) for c in text)
        text = "".join(_SV_MARK + str(_SV_AFTER_Z[c]) if c in _SV_AFTER_Z else c
                       for c in text)
    else:
        text = "".join(_EN_FOLD.get(c, c) for c in text)
    return _without_diacritics(text)


# SOU1965_36, förordet (lagen.nu, Sida 7): namn med prefixen af, van, van der,
# von, von der o.d. placeras efter lika namn utan prefix, medan de, d', de la,
# der o.d. räknas med i sorteringen. Bara svensk sortering; engelsk sortering
# behåller prefixet: biblatex-apa sätter useprefix=true (Kime2023biblatexapa917,
# apa.bbx rad 369), och biblatex-manualen beskriver påslaget useprefix:
# "Ludwig van Beethoven would be cited as "van Beethoven" and alphabetized as
# "Van Beethoven, Ludwig"" (Kime2024biblatex320, alternativet useprefix).
_SV_PREFIX_IGNORED = ("af", "van", "von")
# Artiklar som hör till prefixet: "van der Berg", "van den Akker", "ter Horst".
_SV_PREFIX_ARTICLES = ("der", "den", "de", "dem", "des", "het", "ter", "ten", "zu")


def _sort_surname(surname):
    """Efternamnet som det sorteras: sv tar bort af/van/von (+ artikel), en inte."""
    if LANGUAGE != "sv":
        return surname
    words = surname.split()
    if words and words[0].casefold() in _SV_PREFIX_IGNORED:
        words = words[1:]
        if words and words[0].casefold() in _SV_PREFIX_ARTICLES:
            words = words[1:]
    return " ".join(words)


def _sort_name_element(raw_name):
    """Ett namns plats i sorteringen: (efternamn, prefix, initialer, suffix).

    Efternamnet sorteras med _sort_surname (sv tar bort af/van/von, se
    SOU1965_36 nedan). Prefixet är en brytflagga direkt efter efternamnet:
    SOU1965_36 sorterar på namnet -- "Namn med prefixen af, van, van der,
    von, von der o. d. är i princip placerade efter lika namn utan prefix",
    och dess förteckning är en namnlista ("Ahn", "von Ahn") -- så alla
    Brömssen står före alla von Brömssen, oavsett initialer. Initialerna
    skiljer sedan personer med samma efternamn: UU2026apa7reflist
    (Uppsala universitetsbibliotek, "Cite using APA 7: Reference list"):
    "If there are more than one author with the same surname you sort the
    reference according to first initial." Suffixet (Jr., III) står efter
    initialerna, som i utskriften (Alexander2026apasuffix). Ett klamrat
    gruppnamn sorteras helt -- kommatecknet i {Skolverket, Sverige} klipps
    inte.
    """
    if _is_literal_name(raw_name):
        # Ett gruppnamn sorteras som en titel: McAdoo2022apaalphabetize gäller
        # också författarnamn ("The Smithsonian" alfabetiseras under S).
        return (_title_sort_key(safe_latex_to_text(raw_name).strip()), 0, "", "")
    parts, jr = _parse_name(raw_name)
    surname = " ".join(safe_latex_to_text(p).strip() for p in parts.von + parts.last)
    stripped = _sort_surname(surname)
    jr_text = _format_suffix(jr)
    if jr_text is None:
        jr_text = " ".join(safe_latex_to_text(p).strip() for p in jr)
    return (_sort_text(stripped), 1 if stripped != surname else 0,
            _sort_text(_initials(parts.first)), _sort_text(jr_text))


def _law_lead(entry):
    """Det en lag börjar med i utskriften: 'SFS 2010:800' eller den amerikanska
    lagens namn. '' när upphovet eller titeln inleder, som i andra poster."""
    if entry.get("entrytype", "").lower() not in LEGISLATION_TYPES:
        return ""
    if entry.get("number", "").strip():
        return _legislation_parts(entry)[0]
    return _statute(entry)


def _author_element(entry):
    """(rått namn, redaktörsflagga) för en post.

    Författaren; annars redaktören, utom i ett kapitel där `editor` är
    bokens redaktör och inte upphovsman (som i generate_apa).
    """
    if _law_lead(entry):
        return "", False
    is_chapter = entry.get("entrytype", "").lower() in ("incollection", "inbook")
    raw = entry.get("author", "")
    if not is_chapter and not raw.strip():
        raw = entry.get("editor", "")
        # Flaggan följer utskriften: utan 'Red.' börjar posten som en författares
        return raw, bool(raw.strip() and _editor_label(entry, 1))
    return raw, False


def _author_identity(entry):
    """Författaridentiteten som sortering och årssuffix delar, eller None.

    (utskrivet författarled, redaktörsflagga): exakt det som skiljer två
    suffixgrupper åt. Sorteringens första led är identitetens sorteringsform,
    med identitetstexten som sista brytning, så två identiteter som viks ihop
    i sorteringen ('Smíth'/'Smith') aldrig kan blandas. None när posten
    saknar upphovsman (titeln står då på författarplatsen).
    """
    raw, is_editor = _author_element(entry)
    if not raw.strip():
        return None
    # NFC: identiteten jämförs för likhet, och kanoniskt ekvivalenta led ska
    # ge samma grupp (och samma sortering).
    return (unicodedata.normalize("NFC", _author_lead(raw)), is_editor)


def _author_sort_key(entry):
    """Sorteringsformen av författaridentiteten (#38).

    (namn, has_others, redaktör, identitetstext):
      * namn: en tuple per författare, se _sort_name_element,
      * has_others: 1 för 'and others', så att en ensam författare kommer
        före samma förstaförfattare med medförfattare (PurdueOWLndapa7authors:
        "When an author appears both as a sole author and ... as the first
        author of a group, list the one-author entries first"),
      * redaktör: 0/1, skiljer annars identiska författarled,
      * identitetstext: det utskrivna ledet vikt, som sista brytning.
    Utan författare och redaktör står titeln på författarplatsen
    (PurdueOWLndapa7authors), utan inledande a/an/the
    (McAdoo2022apaalphabetize).
    """
    raw, is_editor = _author_element(entry)
    if not raw.strip():
        title = _law_lead(entry) or _work_title(entry)
        if (entry.get("entrytype", "").lower() == "periodical"
                and title == _join_title(entry.get("title", ""), entry.get("subtitle", ""))):
            # Nummer utan egen titel: beteckningen skrivs först, så sortera på den.
            title = (_titleaddon(entry) or _labels()["issue"]).strip(" []") or title
        title = safe_latex_to_text(title).replace("{", "").replace("}", "")
        key = _title_sort_key(title)
        return (((key, 0, "", ""),), 0, 0, key, title)
    raw_names, has_others = _name_list(raw)
    # Samma trunkering som _person_list skriver ut (19, '…', sista): annars
    # kunde två verk med samma led få olika namnnycklar och splittras.
    raw_names = [name for name in _apa_truncate(raw_names) if name != "..."]
    lead = unicodedata.normalize("NFC", _author_lead(raw))
    return (tuple(_sort_name_element(name) for name in raw_names),
            1 if has_others else 0, 1 if is_editor else 0,
            _sort_text(lead), lead)


def _reference_sort_key(entry):
    """Nyckel för APA 7-ordning av en referenslista (#38).

    (namn, has_others, år, redaktörsflagga, identitetstext vikt, identitetstext,
    titelns ordning). Året står före identitetens brytningar därför att samma
    författares verk ordnas efter år, äldst först, också när ett av dem är
    redigerat (PurdueOWLndapa7authors: "list the entries by the year (earliest
    comes first)", med Agnew, C. R. (Ed.) som exempel bland ensamförfattarens
    verk). Redaktörsflaggan bryter först inom samma år; det har ingen egen
    källa, men utan den skulle ett redigerat verk kunna hamna mellan 2020a och
    2020b, och suffixbokstäverna ska följa listans ordning
    (PurdueOWLndapa7authors, UU2026apa7reflist). Suffixgrupperna delar alltid
    år, så a/b-paren hålls ihop. Titelns ordning är _suffix_sort_key, samma som
    årssuffixen använder.
    """
    names, has_others, is_editor, folded_lead, lead = _author_sort_key(entry)
    year = _entry_year(entry).strip()
    return (names, has_others, year, is_editor, folded_lead, lead,
            _suffix_sort_key(entry))


def get_reference_by_key(citation_key, output_format="apa"):
    """
    Hämtar referens baserat på citation key.

    Args:
        citation_key: Citation key att leta efter (case-insensitive)
        output_format: 'bib' eller en stil i STYLES

    Returns:
        Formaterad referens eller None om ej funnen
    """
    hit = _find_entry(citation_key)
    if not hit:
        return None
    key, entry = hit
    return get_output(key, entry, output_format)


def _query_terms(query_parts):
    """Delar varje sökning på blanksteg till enskilda söktermer, gemener.

    En citerad sökning ("brömssen 2007 reflections") kommer in som ETT
    argument; utan delningen blev den en enda term och träffarna
    orelaterade (#38). Samma regel som den interaktiva shellen, som redan
    delar på blanksteg, så citerad och oseparerad form ger samma resultat.
    Termerna normaliseras till NFC, så att en sökning skriven i NFD matchar
    sökindexet (som också är NFC).
    """
    return [term
            for part in query_parts
            for term in unicodedata.normalize("NFC", part).lower().split()]


def _split_queries(query_parts):
    """Delar söksträngar på '|' till enskilda sökningar (#38).

    Varje -q-värde och de positionella argumenten (sammanfogade) delas,
    så "a | b", ["a", "|", "b"] och -q "a" -q "b" ger samma två sökningar.
    Tomma delar ("a |", "a || b") hoppas över. '|' är alltid separator och
    går inte att söka efter literalt.
    """
    queries = []
    for part in query_parts:
        for piece in part.split("|"):
            piece = piece.strip()
            if piece:
                queries.append(piece)
    return queries


def get_first_search_result(query_terms, output_format="apa"):
    """
    Kör sökning och returnerar första träffen.
    Wrapper för bakåtkompatibilitet.
    """
    return get_top_search_results(query_terms, output_format, limit=1)


def get_top_search_results(query_terms, output_format="apa", limit=1):
    """
    Kör sökning och returnerar de N bästa träffarna.

    Args:
        query_terms: Lista med söktermer
        output_format: 'bib' eller en stil i STYLES
        limit: Antal träffar att returnera

    Returns:
        Formaterad referens(er) eller None om inga träffar
    """
    scored = _top_matches(query_terms, limit)
    if not scored:
        return None

    keys = list(bib_data.keys())
    found = [(keys[item["idx"]], bib_data[keys[item["idx"]]]) for item in scored]
    if output_format in bibber_csl.STYLES:
        refs = _render_csl(found, output_format)
        return "\n".join(refs[key] for key, _entry in found)
    return "\n".join(get_output(key, entry, output_format) for key, entry in found)


def get_top_search_keys(query_terms, limit=1):
    """Citekeys för de N bästa träffarna (#38), i träffordning."""
    scored = _top_matches(query_terms, limit)
    keys = list(bib_data.keys())
    return [keys[item["idx"]] for item in scored]


def _top_matches(query_terms, limit):
    """De N bästa träffarna som _format_scored_entries-dictar, eller []."""
    if not bib_data:
        return []
    qterms = _query_terms(query_terms)
    if not qterms:
        return []
    return _search_and_score_entries(qterms, limit=limit)


def search_multiple(queries, output_format="apa", can_ask=False, ask_all=False,
                    ask=None, key_only=False):
    """Bygger en APA-sorterad referenslista ur flera sökningar (#38).

    Varje sökning väljer sin bästa träff. En osäker sökning (se _uncertain)
    avgörs interaktivt om can_ask är sant, annars hoppas den över med en
    varning på stderr. Två sökningar som pekar på samma post skrivs en gång.
    Listan sorteras som en APA 7-referenslista (se _reference_sort_key) och
    får årssuffix som -k. Med key_only skrivs bara nycklarna, en per rad i
    samma ordning, så att utdata kan läsas tillbaka med --keys -.

    Args:
        queries: lista av sökningar (strängar, redan delade på '|')
        output_format: 'bib' eller en stil i STYLES
        can_ask: interaktion är möjlig (TTY och inte --no-interactive)
        ask_all: fråga om alla sökningar, även de säkra (-i)
        ask: väljarens inläsare (se pick_candidate); None = terminalen
        key_only: skriv nycklar i stället för referenser

    Returns:
        Exitkoden: 0 om listan är komplett, 1 om någon sökning hoppades över.
    """
    found = []
    seen = set()
    skipped = 0
    total = len(queries)
    for number, query in enumerate(queries, 1):
        qterms = _query_terms([query])
        scored = _score_entries(qterms)
        if not scored:
            print(_msg(f"Inga träffar för: {query}", f"No hits for: {query}"),
                  file=sys.stderr)
            skipped += 1
            continue
        candidates = _format_scored_entries(scored, limit=5)
        chosen = None
        if (ask_all and can_ask) or _uncertain(qterms, scored):
            if can_ask:
                chosen = pick_candidate(query, candidates, ask=ask,
                                        number=number, total=total)
            if chosen is None:
                cand_keys = ", ".join(c["key"] for c in candidates)
                print(_msg(f"Osäker sökning hoppades över: {query} (kandidater: {cand_keys})",
                           f"Uncertain query skipped: {query} (candidates: {cand_keys})"),
                      file=sys.stderr)
                skipped += 1
                continue
        else:
            chosen = candidates[0]
        key = chosen["key"]
        if key in seen:
            continue
        seen.add(key)
        found.append((key, bib_data[key]))

    found.sort(key=lambda ke: _reference_sort_key(ke[1]))
    if key_only:
        if found:
            print("\n".join(key for key, _entry in found))
        return 1 if skipped else 0
    outputs = render_list(found, output_format)
    if outputs:
        print("\n\n".join(outputs))
    return 1 if skipped else 0


# -------------------------------------------------
# 5) Standard-lång vy
# -------------------------------------------------
def build_standard_reference_short(entry):
    authors= parse_authors_for_compact(entry,semicolon=False)
    y= parse_year_4chars(entry)
    if y=="????":
        y= "u.å." if LANGUAGE == "sv" else "n.d."

    t= safe_latex_to_text(entry.get("title","Untitled")).strip()
    if t:
        t= t[0].upper()+ t[1:]
    else:
        t="Untitled"

    et= entry.get("entrytype","").lower()
    if et in LEGISLATION_TYPES:
        statute = _statute(entry)
        if statute:
            return statute.replace("*", "")
        designation, ltitle, _ = _legislation_parts(entry)
        return f"{designation}. {ltitle or t}" if designation else (ltitle or t)
    if et=="article":
        source= safe_latex_to_text(entry.get("journaltitle", entry.get("journal",""))).strip()
    elif et=="incollection":
        source= safe_latex_to_text(entry.get("booktitle","")).strip()
    elif et=="book":
        source=""
    elif et in ("phdthesis", "mastersthesis", "thesis"):
        inst = safe_latex_to_text(entry.get("institution", "") or entry.get("school", "") or entry.get("publisher", "")).strip()
        if et == "phdthesis":
            label = "Avh." if LANGUAGE == "sv" else "PhD Thesis"
        elif et == "mastersthesis":
            label = "Examensarb." if LANGUAGE == "sv" else "Master's Thesis"
        else:
            label = entry.get("type", "Thesis").strip()
        source = f"{label}, {inst}" if inst else label
    else:
        source= safe_latex_to_text(entry.get("journal", entry.get("booktitle",""))).strip()

    line= f"{authors} ({y}). {t}"
    if source:
        line+= f". {source}"
    return line

def search_entries(query):
    global last_shown_results, results
    if not bib_data:
        print("Ingen fil är laddad.")
        return

    qterms = [t for t in _query_terms([query]) if t != "--debug"]

    # Steg 1: Poängsätt alla (snabbt, ingen formatering)
    scored_raw = _score_entries(qterms)

    # Steg 2: Räkna perfekta träffar
    num_perfects = sum(1 for idx, score in scored_raw if score >= 100)

    if num_perfects > 5:
        if LANGUAGE == "sv":
            print(f"\nFler än 5 perfekta träffar ({num_perfects}). Kompakt vy...\n")
        else:
            print(f"\nMore than 5 perfect matches ({num_perfects}). Switching to compact view...\n")
        # Formatera för kompakt vy (behöver fler resultat)
        scored = _format_scored_entries(scored_raw, limit=50)
        results = scored
        interactive_result_view_compact(scored, qterms)
        return

    # Steg 3: Formatera bara top 5 för standardvy
    scored = _format_scored_entries(scored_raw, limit=5)
    results = scored
    last_shown_results = scored
    if LANGUAGE=="sv":
        print("\nSökresultat (standardvy, max 5):\n")
    else:
        print("\nSearch results (standard view, max 5):\n")

    keys = list(bib_data.keys())
    for i, item in enumerate(last_shown_results):
        key = keys[item["idx"]]
        e = bib_data[key]
        ref_s= build_standard_reference_short(e)
        print(f"[{i+1}] {ref_s}")
        print(f"    Score: {item['score']:.1f}%\n")

# -------------------------------------------------
# 6) Kompakt vy
# -------------------------------------------------
def parse_authors_for_compact(entry,semicolon=True):
    """Kortform för listvyn: 'Efternamn I', med samma BibTeX-namntolkning
    som _person_list (Kime2024biblatex320, avsnitt 2.2.1); 'and others' blir et al."""
    raw= entry.get("author","") or entry.get("editor","")
    raw_names, has_others= _name_list(raw)
    out=[]
    for name in raw_names:
        if _is_literal_name(name):
            out.append(safe_latex_to_text(name).strip())
            continue
        parts, jr = _parse_name(name)
        suffix = _format_suffix(jr)
        if suffix is None:
            # Samma som i _person_list: en okänd jr-del skrivs som den står.
            out.append(safe_latex_to_text(name).strip())
            continue
        last = " ".join(safe_latex_to_text(p).strip() for p in parts.von + parts.last)
        given = safe_latex_to_text(parts.first[0]).strip() if parts.first else ""
        if last and given:
            base = f"{last} {given[0]}"
        else:
            base = last or safe_latex_to_text(name).strip()
        out.append(f"{base}, {suffix}" if suffix and last else base)
    if has_others:
        etal= _labels()["etal"]
        if out:
            out[-1]= f"{out[-1]} {etal}"
        else:
            out.append(etal)

    if semicolon:
        return "; ".join(out)
    else:
        return ", ".join(out)

def parse_year_4chars(entry):
    y= entry.get("year","")
    if not y:
        d= entry.get("date","")
        if len(d)>=4:
            y=d[:4]
    y= safe_latex_to_text(y).strip()
    if not y:
        y="????"
    return y[:4]

def _prepare_processed_entries():
    """Förbereder sökindex om det inte redan finns i cache."""
    global processed_entries_cache
    if processed_entries_cache is not None:
        return
    # Bygg index on-the-fly (sker bara om cache saknas)
    search_index = _build_search_index(bib_data)
    processed_entries_cache = [(i, s) for i, s in enumerate(search_index)]

def _try_int_year(s):
    """
    Försök tolka 's' som int.
    Om det ej går (ex. '????', 'fort', ''), 
    returnera -999999 (en väldigt låg siffra),
    så hamnar icke-numeriska sist i en fallande sortering.
    """
    try:
        return int(s)
    except ValueError:
        return -999999


def _entry_year(entry):
    """Året som sökning och rendering använder: year, annars date[:4].

    Poster med bara date (86 i kallor.bib) hade aldrig ett år som matchade en
    sifferterm, fast renderingen skriver ut året ur date (parse_year_4chars).
    """
    year = (entry.get("year", "") or "").strip()
    if year:
        return year
    return (entry.get("date", "") or "").strip()[:4]


def _score_entries(qterms):
    """
    Poängsätter entries utan formatering (snabbt).

    Returns:
        Lista av (idx, score) tupler, sorterade fallande på poäng.
    """
    if not qterms:
        return []
    _prepare_processed_entries()
    arr = list(bib_data.values())

    scored = []
    for (idx, combined_lower) in processed_entries_cache:
        ex = 0
        fuzzies = []
        for term in qterms:
            if term.isdigit():
                y = _entry_year(arr[idx])
                if term == y:
                    ex += 1
                else:
                    fz = fuzz.partial_ratio(term, y) / 100
                    fuzzies.append(fz)
            else:
                if term in combined_lower:
                    ex += 1
                else:
                    fz = fuzz.partial_ratio(term, combined_lower) / 100
                    fuzzies.append(fz)
        e_score = (ex / len(qterms)) * 100
        f_score = (sum(fuzzies) / len(qterms)) * 100 if fuzzies else 0
        total = e_score + f_score
        scored.append((idx, total))

    # Sortera på poäng + år
    scored.sort(key=lambda x: (x[1], _try_int_year(_entry_year(arr[x[0]]))), reverse=True)
    return scored


def _without_diacritics(text):
    """Gemener utan diakriter: 'Jönsson' -> 'jonsson'.

    UTS2026uca (UTS #10, avsnitt 1.1): basbokstäverna är det viktigaste, och
    accentskillnader ignoreras när basbokstäverna skiljer sig.
    """
    text = unicodedata.normalize("NFKD", text.casefold())
    return "".join(c for c in text if not unicodedata.combining(c))


def _exact_terms(idx, qterms):
    """Antal termer som matchar posten exakt, som _score_entries räknar det.

    Siffra jämförs med year-fältet, andra termer med sökindexets text
    (titel + författare + tidskrift). Diakriter viks bort: sökningen matchar
    redan 'Jönsson' fuzzy för 'jonsson', och regeln ska inte flagga en
    korrekt träff för det.
    """
    _prepare_processed_entries()
    entry = list(bib_data.values())[idx]
    combined = _without_diacritics(processed_entries_cache[idx][1])
    n = 0
    for term in qterms:
        if term.isdigit():
            if term == _entry_year(entry):
                n += 1
        elif _without_diacritics(term) in combined:
            n += 1
    return n


def _uncertain(qterms, scored):
    """Sant när det bästa valet är osäkert (#38).

    Osäkert när toppen inte matchar alla termer exakt, eller när tvåan har
    samma poäng som toppen: då avgör tiebreak (år), inte poängen. Mätt mot
    kallor.bib med tools/measure_uncertainty.py (hela biblioteket, hundratals
    sökningar): regeln fångade alla felaktiga toppar med 0 falska larm och 0
    missar. En marginalregel (< 10 poäng eller >= 90 % av toppen) gav samma
    fångster men flera falska larm.

    Utan träffar finns inget val: då är svaret osäkert (True), aldrig en krasch.
    """
    if not scored:
        return True
    top_idx, top_score = scored[0]
    second = scored[1][1] if len(scored) > 1 else 0.0
    return _exact_terms(top_idx, qterms) < len(qterms) or second >= top_score - 1e-9


def _format_scored_entries(scored, limit=None):
    """
    Formaterar poängsatta entries för visning.

    Args:
        scored: Lista av (idx, score) tupler
        limit: Max antal att formatera (None = alla)
    """
    arr = list(bib_data.values())
    if limit is not None:
        scored = scored[:limit]

    out = []
    keys = list(bib_data.keys())
    for idx, total in scored:
        authors_s = parse_authors_for_compact(arr[idx], semicolon=True)
        y_s = parse_year_4chars(arr[idx])
        ti = safe_latex_to_text(arr[idx].get("title", "Untitled")).strip()
        out.append({
            "idx": idx,
            "key": keys[idx],
            "score": total,
            "authors": authors_s,
            "year": y_s,
            "title": ti
        })
    return out


def _search_and_score_entries(qterms, limit=None):
    """
    Söker, poängsätter och formaterar entries.
    Wrapper för bakåtkompatibilitet.
    """
    scored = _score_entries(qterms)
    return _format_scored_entries(scored, limit)

# *** Här är de nya trunkeringsfunktionerna *** #

def truncate_in_middle_bigstring(line, qterms, max_len):
    """
    EN trunkering för hela kompakt-raden. 
    Bevarar "söktermer" i mitten. 
    Sätter "..." i mitten om för lång.
    """
    orig_len= len(line)
    if orig_len<= max_len:
        if DEBUG_MODE:
            print(f"Debug: no trunk needed => raw_line_len={orig_len} <= {max_len}", file=sys.stderr)
        return line

    # Låt oss välja t.ex. keep_start=40, keep_end=40, men om max_len=95 => 40+40=80 => 
    # kvar 15 tecken för "..." i mitten. 
    # Om max_len <80 => justera.
    keep_start= min(40, max_len//2)
    keep_end=   min(40, max_len//2)

    if DEBUG_MODE:
        print(f"Debug: truncate_in_middle_bigstring => orig_len={orig_len}, max_len={max_len}, keep_start={keep_start}, keep_end={keep_end}", file=sys.stderr)

    # leta söktermer
    positions=[]
    low_line= line.lower()
    for t in qterms:
        start=0
        while True:
            pos= low_line.find(t.lower(), start)
            if pos==-1:
                break
            endp= pos+ len(t)
            positions.append((pos,endp))
            start=endp

    if not positions:
        # ingen sökterm => klipp i mitten
        if max_len<(keep_start+keep_end):
            # klipp i slutet
            truncated= line[:max_len]
            if DEBUG_MODE:
                print(f"Debug: no search terms => direct cut => len={len(truncated)}", file=sys.stderr)
            return truncated
        trunked= line[:keep_start] + "..." + line[-keep_end:]
        if len(trunked)> max_len:
            trunked= trunked[:max_len]
        if DEBUG_MODE:
            print(f"Debug: trunked-len={len(trunked)}", file=sys.stderr)
        return trunked

    # vi har söktermer => bevara mitten
    minpos= min(x[0] for x in positions)
    maxpos= max(x[1] for x in positions)

    left_part= line[:keep_start]
    middle   = line[minpos:maxpos]
    right_part= line[-keep_end:]

    combined= left_part+ middle+ right_part
    if len(combined)<= max_len:
        if DEBUG_MODE:
            print(f"Debug: combined-len={len(combined)} => no further trunk.", file=sys.stderr)
        return combined

    # sätt in "..."
    SEP="..."
    candidate= left_part+ SEP+ middle+ SEP+ right_part
    cand_len= len(candidate)
    if DEBUG_MODE:
        print(f"Debug: candidate-len={cand_len} vs max={max_len}", file=sys.stderr)
    if cand_len<= max_len:
        return candidate

    # klipp mer i left_part / right_part
    over= cand_len- max_len
    half= over//2
    left_part= left_part[: max(0, len(left_part)-half)]
    rest= over- half
    if rest< len(right_part):
        right_part= right_part[rest:]
    else:
        right_part=""

    final= left_part+ SEP+ middle+ SEP+ right_part
    if len(final)> max_len:
        final= final[:max_len]
    if DEBUG_MODE:
        print(f"Debug: final-len={len(final)}. over={over}", file=sys.stderr)
    return final


def trunk_in_middle(text, query_terms, max_len, keep_start=7, keep_end=7):
    """
    Trunkerar 'text' i *mitten* om den överskrider max_len.
    - Bevarar söktermer (om texten innehåller dem).
    - Sätter in "..." i mitten.
    - 'keep_start' tecken i början och 'keep_end' i slutet är minimimått 
      (men om söktermer ligger i de områdena kan det bli lite större).

    Returnerar en trunkerad sträng (eller originalsträngen om len <= max_len).
    """
    txt = text.strip()
    if len(txt) <= max_len:
        if DEBUG_MODE:
            print(f"Debug: trunk_in_middle => no trunk, len={len(txt)} <= {max_len}", file=sys.stderr)
        return txt

    # Hitta positioner för söktermer
    positions = []
    lo_txt = txt.lower()
    for t in query_terms:
        start_i = 0
        t_low = t.lower()
        while True:
            pos = lo_txt.find(t_low, start_i)
            if pos == -1:
                break
            endp = pos + len(t_low)
            positions.append((pos, endp))
            start_i = endp

    if DEBUG_MODE:
        print(f"Debug: trunk_in_middle => len={len(txt)}, max_len={max_len}, #positions={len(positions)}", file=sys.stderr)

    if not positions:
        # Ingen sökterm => enkel klipp
        if max_len < (keep_start + keep_end):
            return txt[:max_len]
        trunked = txt[:keep_start] + "..." + txt[-keep_end:]
        if len(trunked) > max_len:
            trunked = trunked[:max_len]
        return trunked

    # Finns söktermer => bevara området [minpos : maxpos]
    minpos = min(p[0] for p in positions)
    maxpos = max(p[1] for p in positions)

    left_part = txt[:keep_start]
    middle_part = txt[minpos:maxpos]
    right_part = txt[-keep_end:]
    combined = left_part + middle_part + right_part

    if len(combined) <= max_len:
        # Allt får plats
        return combined

    SEP = "..."
    candidate = left_part + SEP + middle_part + SEP + right_part
    if len(candidate) <= max_len:
        return candidate

    # Fortfarande för långt => klipp lite i left_part & right_part
    over = len(candidate) - max_len
    cut_half = over // 2
    left_part = left_part[: max(0, len(left_part) - cut_half)]
    rest = over - cut_half
    if rest < len(right_part):
        right_part = right_part[rest:]
    else:
        right_part = ""
    final = left_part + SEP + middle_part + SEP + right_part
    if len(final) > max_len:
        final = final[:max_len]
    return final



def build_compact_line(index, score, key, authors, year, title, query_terms, max_len=95):
    """
    Bygger en rad: "[i] score% | key | authors | year | title".
    Returnerar strängen om len <= max_len, annars anropar 'truncate_line_exact(...)'
    för att få EXAKT max_len tecken och bevara kolumner + söktermer i möjligaste mån.
    """
    prefix = f"[{index}] {score:.1f}%"
    raw_line = f"{prefix} | {key} | {authors} | {year} | {title}"

    if len(raw_line) <= max_len:
        # Ingen trunkering behövs
        return raw_line

    # Annars => trunkera i ETT pass => EXACT 'max_len'. keep_start täcker
    # hela nyckeln, så att den aldrig klipps mitt i.
    keep_start = len(prefix) + 3 + len(key) + 3
    final_line = truncate_line_exact(raw_line, query_terms, max_len, keep_start=keep_start)
    return final_line


def truncate_line_exact(line, query_terms, max_len=95, keep_start=10, keep_end=10):
    """
    Försöker bygga en EXAKT max_len-teckens variant av 'line'.
    Metoden:
      1) Om len(line) <= max_len => return direkt.
      2) Skapa 'must_keep'-segment för:
         a) (0..keep_start)
         b) (len(line)-keep_end..len(line))
         c) Alla förekomster av kolumnseparatorn " | "
         d) Alla förekomster av söktermer (ex. "niemi")
      3) Slå ihop överlappande segment -> en 'merged' lista.
      4) Räkna summan av segmentlängder => keepLen
         - Om keepLen >= max_len => klipp i slutet => line[:max_len].
         - Annars => "fyll" text mellan segmenten i ordning tills du nått max_len.
      5) Om vi klipper bort något i mitten => sätt in "..." vid mittklippet
         (eller i slutet, beroende på val). 
      6) Se till att slutlängden blir EXACT max_len (pad med spaces eller klipp i slutet).
    """

    n = len(line)
    if n <= max_len:
        return line

    # 1) Skapa en "måste-ha"-lista
    #    => en samling (start, end) som vi inte vill klippa bort
    must_keep = []

    # a) Början
    must_keep.append((0, keep_start))
    # b) Slut
    must_keep.append((n - keep_end, n))

    # c) Söktermer
    lower_line = line.lower()
    for t in query_terms:
        t_low = t.lower()
        start_i = 0
        while True:
            pos = lower_line.find(t_low, start_i)
            if pos == -1:
                break
            endp = pos + len(t_low)
            must_keep.append((pos, endp))
            start_i = endp

    # d) Kolumnseparatorn " | "
    sep_str = " | "
    start_sep = 0
    while True:
        isep = line.find(sep_str, start_sep)
        if isep == -1:
            break
        must_keep.append((isep, isep + len(sep_str)))  # ex (pos, pos+3)
        start_sep = isep + len(sep_str)

    # Rensa felaktiga segment
    # ex. om keep_start > n
    new_keep = []
    for (s0, e0) in must_keep:
        if e0 > s0 and s0 < n:
            # Kapa segmentet inom [0..n]
            ns = max(0, s0)
            ne = min(n, e0)
            if ne > ns:
                new_keep.append((ns, ne))
    must_keep = new_keep

    # 2) Slå ihop överlapp
    must_keep.sort(key=lambda x: x[0])
    merged = []
    current = None
    for seg in must_keep:
        if current is None:
            current = seg
        else:
            if seg[0] <= current[1]:
                # överlapp => förena
                current = (current[0], max(current[1], seg[1]))
            else:
                merged.append(current)
                current = seg
    if current:
        merged.append(current)

    # 3) Summera "måste-ha"
    keep_len = sum(e0 - s0 for (s0, e0) in merged)

    if DEBUG_MODE:
        print(f"Debug: truncate_line_exact => raw_len={n}, max_len={max_len}, keepLen={keep_len}, segments={merged}", file=sys.stderr)

    # 4) Om keepLen >= max_len => klipp i slutet => line[:max_len]
    if keep_len >= max_len:
        truncated = line[:max_len]
        # Du KAN här lägga in "..." i slutet om du vill markera avklipp
        return truncated

    # 5) Summan < max_len => vi försöker "foga in" text mellan segmenten
    #    i sekvens => Ofta får man "alla" must_keep + "en del" av mittentext
    out = []
    total_used = 0
    last_end = 0
    for (s0, e0) in merged:
        # Först "gap" [last_end..s0] om det ryms
        gap_len = s0 - last_end
        need = total_used + gap_len
        if need >= max_len:
            # => vi tar så mycket av gapen som får plats
            take = max_len - total_used
            out.append(line[last_end : last_end + take])
            total_used += take
            break
        else:
            # hela gap
            out.append(line[last_end : s0])
            total_used += gap_len

        # Sedan segmentet [s0..e0]
        seg_len = e0 - s0
        need2 = total_used + seg_len
        if need2 >= max_len:
            take = max_len - total_used
            out.append(line[s0 : s0 + take])
            total_used += take
            break
        else:
            out.append(line[s0 : e0])
            total_used += seg_len

        last_end = e0
        if total_used >= max_len:
            break

    final = "".join(out)
    if len(final) < n:
        # => vi har klippt bort något
        # Du kan välja att sätta "..." i mitten eller i slutet
        # i en minimal variant => if len(final)==max_len => ersätt sista 3 tecken med "..."
        if len(final) == max_len:
            final = final[:-3] + "..."
        else:
            # om final < max_len => fyll på med blanksteg?
            pass

    # Se till EXACT
    if len(final) > max_len:
        final = final[:max_len]
    elif len(final) < max_len:
        # fyll ut med blanksteg om du vill EXAKT 95
        final += " " * (max_len - len(final))

    return final

# -------------------------------------------------
# 7) Kompaktsök
# -------------------------------------------------
def search_entries_compact(query, max_results=10):
    global last_shown_results, original_results
    if not bib_data:
        print("Ingen fil är laddad.")
        return
    qterms = [t for t in _query_terms([query]) if t != "--debug"]

    scored = _search_and_score_entries(qterms, limit=max_results)
    last_shown_results = scored
    original_results = scored  # Spara ursprungliga resultat


    if LANGUAGE=="sv":
        print(f"\nSökresultat (kompakt vy, {max_results} rader):\n")
    else:
        print(f"\nSearch results (compact view, {max_results} rader):\n")

    for i, s in enumerate(scored):
        line= build_compact_line(
            index= i+1,
            score= s["score"],
            key= s["key"],
            authors= s["authors"],
            year= s["year"],
            title= s["title"],
            query_terms= qterms,
            max_len= COMPACT_MAX_CHARS
        )
        print(line)

# -------------------------------------------------
# 8) Interaktiv
# -------------------------------------------------
def pick_candidate(query, candidates, ask=None, number=None, total=None):
    """Låter användaren välja bland kandidaterna till en osäker sökning (#38).

    Sökningen och kandidaterna skrivs till stderr (stdout är listan) som
    kompakta rader med nyckel, och svaret läses med ask, en funktion utan
    argument som returnerar en sträng. Default är input(), alltså
    terminalen; ett test skickar in en egen funktion och behöver ingen TTY.
    Tom rad eller 's' hoppar över, liksom EOF och Ctrl-C; ett nummer utanför
    listan frågar om.

    Args:
        query: sökningen som är osäker
        candidates: lista ur _format_scored_entries (med 'key' och 'idx')
        ask: inläsaren; None = input
        number, total: sökningens plats i raden av sökningar, för rubriken

    Returns:
        Den valda kandidaten, eller None för att hoppa över sökningen.
    """
    if ask is None:
        ask = input
    if number is not None and total is not None:
        head = _msg(f"Osäker sökning {number} av {total}: {query}",
                    f"Uncertain query {number} of {total}: {query}")
    else:
        head = _msg(f"Osäker sökning: {query}", f"Uncertain query: {query}")
    print(head, file=sys.stderr)
    for i, cand in enumerate(candidates, 1):
        print(build_compact_line(index=i, score=cand["score"], key=cand["key"],
                                 authors=cand["authors"], year=cand["year"],
                                 title=cand["title"], query_terms=[],
                                 max_len=COMPACT_MAX_CHARS), file=sys.stderr)
    prompt = _msg(f"Välj 1-{len(candidates)}, s för att hoppa över > ",
                  f"Choose 1-{len(candidates)}, s to skip > ")
    while True:
        print(prompt, end="", file=sys.stderr)
        try:
            answer = ask().strip().casefold()
        except EOFError:
            # Ctrl-C bryter hela körningen (exit 130 i main), bara EOF hoppar över.
            print(file=sys.stderr)
            return None
        if answer in ("", "s"):
            return None
        if answer.isdigit() and 1 <= int(answer) <= len(candidates):
            return candidates[int(answer) - 1]


def build_compact_tokens(results, query_terms, selected_index):
    """
    Returnerar en lista av (style_str, text)-tupler.
    Varje 'rad' är "[i] score% | authors | year | title", 
    men om i == selected_index -> lägg till 'reverse' i stilen.
    """
    tokens: StyleAndTextTuples = []

    for i, r in enumerate(results):
        # Bygg själva radsträngen (samma som i build_compact_line)
        line = build_compact_line(
            index = i+1,
            score = r["score"],
            key = r["key"],
            authors = r["authors"],
            year = r["year"],
            title = r["title"],
            query_terms = query_terms,
            max_len = COMPACT_MAX_CHARS
        )
        line += "\n"  # radbrytning

        # Om denna rad är 'vald' => style = "reverse"
        style_here = "reverse" if i == selected_index else ""

        # Dela upp radsträngen i ett enda token (eller om du vill finfördela).
        tokens.append( (style_here, line) )

    return tokens

def render_lines_with_highlight(lines, selected_index):
    """
    Returnerar en enda sträng med \n-separerade rader,
    där rad nr `selected_index` har ANSI-escape för 'reverse' (d.v.s. invert).
    """
    out = []
    for i, line in enumerate(lines):
        if i == selected_index:
            # \x1b[7m => Sätt terminalen i 'reverse'
            # \x1b[0m => Återställ stil
            out.append(f"\x1b[7m{line}\x1b[0m")
        else:
            out.append(line)
    return "\n".join(out)

def _result_key(result):
    """Citekeyn för en träff i en resultatlista.

    Formaterade träffar bär nyckeln själva ("key", se
    _format_scored_entries); saknas den faller vi tillbaka på "idx",
    alltså postens plats i bib_data, som _do_copy gjorde förr.
    """
    key = result.get("key")
    if key:
        return key
    keys = list(bib_data.keys())
    return keys[result["idx"]]


def _copy_text_for_result(result, kind="reference"):
    """Texten som kopieras för en träff: referensen eller citekeyn."""
    key = _result_key(result)
    if kind == "key":
        return key
    return get_output(key, bib_data[key], STYLE)


def _existing_file(path, dirs):
    """Filen som path pekar på från någon av katalogerna, eller None. En
    absolut sökväg låter os.path.join stå som den är."""
    options = (_from_dir(path, d) for d in dirs)
    return next(filter(os.path.isfile, options), None)


def _from_dir(path, directory):
    return os.path.normpath(os.path.join(directory, os.path.expanduser(path)))


def _linked_paths(field, dirs):
    """Sökvägarna i ett file-fält: JabRefs 'beskrivning:sökväg:typ', flera
    åtskilda med ';' och med \\ som skyddstecken, eller en ren sökväg.
    En ren sökväg får själv innehålla ':' och ';', så en läsning som är en
    fil på disk går före uppdelningen."""
    field = (field or "").strip()
    if _existing_file(field, dirs):
        return [field]
    paths = []
    for part in re.split(r"(?<!\\);", field):
        part = part.strip()
        if _existing_file(part, dirs):
            paths.append(part)
            continue
        bits = re.split(r"(?<!\\):", part)
        path = ":".join(bits[1:-1]) if len(bits) > 2 else part
        path = re.sub(r"\\([:;\\])", r"\1", path).strip()
        if path:
            paths.append(path)
    return paths


def _launch(path):
    """Öppnar filen i systemets program. Returnerar ett felmeddelande, eller
    None. xdg-open kan leva lika länge som programmet: efter två sekunder
    räknas filen som öppnad."""
    opener = "open" if sys.platform == "darwin" else "xdg-open"
    try:
        proc = subprocess.Popen([opener, path], stdin=subprocess.DEVNULL,
                                stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL,
                                start_new_session=True)
        code = proc.wait(timeout=2)
    except subprocess.TimeoutExpired:
        return None
    except OSError as e:
        return str(e)
    return f"{opener}: exit {code}" if code else None


def open_linked_file(key):
    """Öppnar filen som är länkad till posten. Returnerar (lyckades, meddelande).

    Saknar posten egen fil öppnas crossref-förälderns, t.ex. tidskriftsnumret
    som artikeln står i. Av flera filer öppnas den första som finns på disk,
    och meddelandet nämner de andra."""
    entry = bib_data[key]
    def linked(owner, entry):
        dirs = bib_dirs.get(owner) or [os.getcwd()]
        return owner, dirs, _linked_paths(entry.get("file"), dirs)

    owner, dirs, paths = linked(key, entry)
    if not paths:
        parent = _find_entry(entry.get("crossref", "").strip("{} "))
        if parent:
            owner, dirs, paths = linked(*parent)
    if not paths:
        return False, _msg(f"{key} har ingen länkad fil.", f"{key} has no linked file.")
    found = [_existing_file(p, dirs) for p in paths]
    path = next(filter(None, found), None)
    if not path:
        listed = ", ".join(_from_dir(p, dirs[0]) for p in paths)
        return False, _msg(f"Filen för {owner} finns inte eller är ingen fil: {listed}",
                           f"The file for {owner} does not exist or is not a file: {listed}")
    error = _launch(path)
    if error:
        return False, _msg(f"Kunde inte öppna {path} ({error})",
                           f"Could not open {path} ({error})")
    text = path if owner == key else _msg(
        f"{path} ({key} har ingen egen fil; det här är filen för {owner})",
        f"{path} ({key} has no file of its own; this is the file for {owner})")
    others = [p for p, f in zip(paths, found) if f != path]
    if others:
        text += "\n" + _msg("Fler länkade filer: ", "Other linked files: ") + ", ".join(others)
    return True, text


def _render_error(e):
    return _msg(f"Referenserna kunde inte sättas: {e}",
                f"The references could not be rendered: {e}")


def _copied_label(kind="reference"):
    """Bekräftelsen säger vad som kopierades eller öppnades, på aktuellt språk."""
    if kind == "error":
        return _msg("Inget kopierat", "Nothing copied")
    if kind == "open":
        return _msg("Fil öppnad", "File opened")
    if kind == "open_error":
        return _msg("Ingen fil öppnad", "No file opened")
    if kind == "key":
        return "Nyckel kopierad" if LANGUAGE == "sv" else "Key copied"
    return "Referens kopierad" if LANGUAGE == "sv" else "Reference copied"


def _do_copy(index, kind="reference"):
    """Kopiera referens eller citekey från den aktuella listan."""

    # Debug-info
    debug_log(f"Kopiering: Försöker kopiera index {index} från {len(last_shown_results)} resultat.")

    if index < 0 or index >= len(last_shown_results):
        print("Ogiltigt index.")
        return

    result = last_shown_results[index]
    try:
        text = _copy_text_for_result(result, kind)
    except bibber_csl.CslError as e:
        print(_render_error(e))
        return

    # Output till användaren: etiketten säger om det är referensen eller
    # nyckeln som ligger i urklippet.
    print(f"\n{_copied_label(kind)}: {text}\n")
    copy_to_clipboard(text)
    debug_log(f"{_copied_label(kind)}: {text}")


def _do_open(index):
    """Öppna den länkade filen för en träff i den senast visade listan."""
    if not 0 <= index < len(last_shown_results):
        print(_msg("Ogiltigt index.", "Invalid index."))
        return
    ok, text = open_linked_file(_result_key(last_shown_results[index]))
    print(f"\n{_copied_label('open')}: {text}\n" if ok else text)


def _print_help():
    if LANGUAGE=="sv":
      print("""
Kommandon:
  ladda <fil>           : Ladda .bib
  sök <termer>          : Standard sök
  sc <termer> [antal]   : Kompakt sök
  kopiera <index>       : Kopiera referens
  nyckel <index>        : Kopiera citekey
  öppna <index>         : Öppna den länkade filen
  lang <sv|en>          : Byt språk
  hjälp                 : Denna hjälp
  avsluta               : Avsluta
""")
    else:
      print("""
Commands:
  load <file>           : Load .bib
  search <terms>        : Standard search
  sc <terms> [n]        : Compact search
  copy <index>          : Copy reference
  key <index>           : Copy citekey
  open <index>          : Open the linked file
  lang <sv|en>          : Switch language
  help                  : This help
  exit                  : Quit
""")

def interactive_shell():
    _ensure_interactive_imports()
    session = PromptSession(history=FileHistory(HISTORY_FILE))

    while True:
        try:
            if LANGUAGE=="sv":
                line= session.prompt("\nKommando > ").strip()
            else:
                line= session.prompt("\nCommand > ").strip()

            if not line:
                continue
            args= line.split()
            cmd= args[0].lower()

            if cmd.isdigit():
                _do_copy(int(cmd)-1)
                continue

            if cmd in ["exit","quit","avsluta"]:
                if LANGUAGE=="sv":
                    print("Avslutar...\n")
                else:
                    print("Exiting...\n")
                break

            if cmd in ["help","hjälp"]:
                _print_help()
                continue

            if cmd in ["load","ladda"]:
                if len(args)<2:
                    print("Usage: load <file> / ladda <fil>")
                    continue
                load_bibtex(args[1])
                continue

            if cmd in ["search","sök"]:
                if len(args)<2:
                    print("Usage: search <terms> / sök <termer>")
                    continue
                q= " ".join(args[1:])
                search_entries(q)
                continue

            if cmd in ["sc","sökc","sökcompact","searchcompact"]:
                maxres=10
                try:
                    mi= int(args[-1])
                    q=" ".join(args[1:-1])
                    maxres=mi
                except ValueError:
                    q=" ".join(args[1:])
                if not q:
                    print("Usage: sc <terms> [n] / sökc <termer> [antal]")
                    continue
                search_entries_compact(q,maxres)
                continue

            if cmd in ["copy","kopiera"]:
                if len(args)<2:
                    print("Usage: copy <index> / kopiera <index>")
                    continue
                try:
                    ix= int(args[1])-1
                    _do_copy(ix)
                except ValueError:
                    print("Ange en siffra.\n")
                continue

            # nyckel/key kopierar citekeyn i stället för referensen,
            # med samma indexering och felmeddelanden som kopiera/copy.
            if cmd in ["key","nyckel"]:
                if len(args)<2:
                    print("Usage: key <index> / nyckel <index>")
                    continue
                try:
                    ix= int(args[1])-1
                    _do_copy(ix, kind="key")
                except ValueError:
                    print("Ange en siffra.\n")
                continue

            # Bara med en siffra: "open access" är en sökning.
            if cmd in ["open", "öppna"] and len(args) == 2 and args[1].isdecimal():
                _do_open(int(args[1]) - 1)
                continue

            if cmd in ["lang","language"]:
                if len(args)<2:
                    print(f"Current language: {LANGUAGE}")
                    continue
                nl= args[1].lower()
                if nl in ["sv","en"]:
                    save_language_setting(nl)
                    if nl=="sv":
                        print("Språk satt till svenska.")
                    else:
                        print("Language set to English.")
                else:
                    print("Invalid language (only 'sv' or 'en').")
                continue

            # Anta att okänt kommando är söktermer
            if bib_data:
                search_entries(line)
            else:
                if LANGUAGE == "sv":
                    print("Ingen fil laddad. Använd 'ladda <fil>' först.")
                else:
                    print("No file loaded. Use 'load <file>' first.")
        except (EOFError,KeyboardInterrupt):
            if LANGUAGE=="sv":
                print("\nAvslutar...\n")
            else:
                print("\nExiting...\n")
            break

# -------------------------------------------------
# Interaktiv kompakt vy
# -------------------------------------------------
def _list_view_title():
    """Titelraden i listvyn, med tangenterna på aktuellt språk."""
    if LANGUAGE == "sv":
        return "(Enter=kopiera referens, k=kopiera nyckel, o=öppna fil, /=filter, PageUp/Down, Up/Down, q=avsluta)"
    return "(Enter=copy reference, k=copy key, o=open file, /=filter, PageUp/Down, Up/Down, q=quit)"


def interactive_result_view_compact(results, query_terms):
    """
    Interaktiv kompakt vy baserad på Window+FormattedTextControl i stället för TextArea.
    Fungerar även i äldre prompt_toolkit-versioner.
    Vi använder en scrollbar, highlightar vald rad och kan trycka "enter" etc.

    - vyn äger den visade listan (shown, filtrerad eller ursprunglig);
      filterdialogen sätter den via callbacken on_show, så att
      markering, upp/ned och kopiering alltid avser de rader som syns.
    """
    _ensure_interactive_imports()
    global original_results, last_shown_results
    global body_window

    original_results = results
    last_shown_results = results

    # Start med selected_row = 0
    selected_row = 0

    # Den visade listan: ursprunglig, eller filtrerad efter '/'.
    # All navigering och kopiering läser shown, aldrig results direkt.
    shown = results

    # En liten funktion som bygger tokens-listan (en rad => ev. "reverse")
    def build_tokens_for_current_view():
        return build_compact_tokens(shown, query_terms, selected_row)

    # Skapa en FormattedTextControl baserat på tokens
    body_control = FormattedTextControl(
        text=build_tokens_for_current_view(),
        focusable=True,
    )

    # Skapa en Window + scrollbar
    body_window = Window(
        content=body_control,
        right_margins=[ScrollbarMargin()],
        wrap_lines=False,
        dont_extend_height=False,
        dont_extend_width=False,
    )

    kb = KeyBindings()
    floats = []

    def set_shown(new_results):
        """Sätt den visade listan, nollställ markeringen och rita om.

        Ritar om via body_control.text (samma kontroll som fönstret
        visar), så att markeringen på första raden syns och upp/ned
        fortsätter att skriva till den kontroll som faktiskt visas.
        """
        nonlocal shown, selected_row
        shown = new_results
        selected_row = 0
        body_control.text = build_tokens_for_current_view()

    @kb.add("q")
    def _(event):
        event.app.exit()

    @kb.add("up")
    def on_up(event):
        nonlocal selected_row
        if selected_row > 0:
            selected_row -= 1
        body_control.text = build_tokens_for_current_view()

    @kb.add("down")
    def on_down(event):
        nonlocal selected_row
        if selected_row < len(shown) - 1:
            selected_row += 1
        body_control.text = build_tokens_for_current_view()

    def copy_selected(kind):
        """Kopiera referens eller citekey för markerad träff och visa vad."""
        if 0 <= selected_row < len(shown):
            try:
                text = _copy_text_for_result(shown[selected_row], kind)
            except bibber_csl.CslError as e:
                show_popup_dialog(_render_error(e), floats, body_window, kind="error")
                return
            copy_to_clipboard(text)
            show_popup_dialog(text, floats, body_window, kind=kind)

    @kb.add("enter")
    def on_enter(event):
        copy_selected("reference")

    @kb.add("k")
    def on_k(event):
        # Hit når k bara i listvyn: filterdialogen har egna bindningar och får k som text där.
        copy_selected("key")

    @kb.add("o")
    def on_o(event):
        if 0 <= selected_row < len(shown):
            ok, text = open_linked_file(_result_key(shown[selected_row]))
            show_popup_dialog(text, floats, body_window, kind="open" if ok else "open_error")

    @kb.add("/")
    def on_slash(event):
        # Filtreringsdialog; on_show sätter vyns visade lista.
        show_filter_dialog(results, body_window, floats, set_shown)

    @kb.add("backspace")
    def on_backspace(event):
        """
        Återställ till originalresultat om ingen dialogruta är öppen.
        """
        global last_shown_results
        if not floats:
            debug_log("Backspace trycktes: återställer resultat.")
            last_shown_results = results
            set_shown(results)
        else:
            debug_log("Backspace ignorerades: dialogruta är öppen.")

    @kb.add("pageup")
    def page_up(event):
        w = body_window
        info = w.render_info
        if info:
            page_size = info.window_height
            new_val = max(0, w.vertical_scroll - page_size)
            w.vertical_scroll = new_val

    @kb.add("pagedown")
    def page_down(event):
        w = body_window
        info = w.render_info
        if info:
            page_size = info.window_height
            max_scroll = info.content_height - info.window_height
            new_val = min(max_scroll, w.vertical_scroll + page_size)
            w.vertical_scroll = new_val

    frame = Frame(
        body_window,
        title=_list_view_title()
    )

    root_container = FloatContainer(content=frame, floats=floats)
    layout = Layout(root_container)

    app = Application(
        layout=layout,
        key_bindings=kb,
        full_screen=True
    )
    app.run()


def _filter_results(results, query):
    """Resultat där nyckeln, författarna, titeln eller året innehåller sökordet."""
    query = query.lower().strip()
    return [
        r for r in results
        if query in r["key"].lower()
        or query in r["authors"].lower()
        or query in r["title"].lower()
        or query in r["year"].lower()
    ]


def show_filter_dialog(results, text_area, floats_list, on_show):
    """
    Visar en modal dialog för att filtrera resultat.
    Vid [Enter] kallas apply_filter(), som ger den filtrerade listan
    till on_show (vyns callback, som sätter den visade listan).
    Vid [Escape] stängs rutan. När rutan stängs, återställs
    tangentbindningarna och fokus till 'text_area'.
    """
    input_box = TextArea(
        text="",
        multiline=False,  # Enkelradsinmatning
        wrap_lines=False,
    )

    def apply_filter():
        """Filtrera resultat baserat på sökterm och uppdatera vyn."""
        query = input_box.text.lower().strip()
        debug_log(f"Filtrering: Sökterm är '{query}'.")

        filtered_results = _filter_results(results, query)

        debug_log(f"Filtrering: {len(filtered_results)} resultat matchar.")

        if not filtered_results:
            # Inga träffar: den visade listan lämnas orörd.
            debug_log("Inga träffar för filtret.")
        else:
            # Uppdatera globala last_shown_results och vyns visade lista
            global last_shown_results
            last_shown_results = filtered_results
            debug_log(f"Filtrering: Uppdaterade last_shown_results med {len(filtered_results)} resultat.")
            on_show(filtered_results)

        close_dialog()

    def reset_filter():
        """Återställ till den ursprungliga listan och visningen."""
        global last_shown_results
        debug_log("Återställer till ursprungliga resultat.")

        last_shown_results = results
        debug_log(f"Antal resultat i återställd lista: {len(results)}.")

        on_show(results)
        close_dialog()

    def close_dialog():
        """Stänger dialogen, återställer tangentbindningar och fokus."""
        if floats_list:
            floats_list.pop()
        app.key_bindings = old_key_bindings
        get_app().layout.focus(text_area)

    # Lokala tangentbindningar för dialogfönstret
    local_kb = KeyBindings()

    @local_kb.add("enter")
    def _(event):
        apply_filter()

    @local_kb.add("escape")
    def _(event):
        close_dialog()

    # Skapa själv Dialog-objektet
    dlg = Dialog(
        title="Filtrera resultat",
        body=input_box,
        buttons=[],  # Inga knappar
        width=60,
        modal=True,
    )

    # Lägg till dialogen i floats
    app = get_app()
    floats_list.append(Float(content=dlg))

    # Spara de gamla tangentbindningarna och sätt nya
    old_key_bindings = app.key_bindings
    app.key_bindings = local_kb

    # Sätt fokus på inmatningsrutan
    app.layout.focus(input_box)


def show_popup_dialog(text, floats_list, text_area, kind="reference"):
    """
    Visar en modal dialog med 'text': det kopierade, eller filen som öppnades.
    Titeln säger vilket (kind) på aktuellt språk. Stängs med Enter eller Escape. När den stängs
    återställs tangentbindningar och fokus till 'text_area'.
    """
    text_area_dialog = TextArea(
        text=text,
        read_only=True,
        wrap_lines=True
    )

    # Lokala tangentbindningar för dialogen.
    local_kb = KeyBindings()

    def close_dialog():
        """Ta bort dialogen och återställ fokus + key_bindings."""
        if floats_list:
            floats_list.pop()
        app.key_bindings = old_key_bindings  # Återställ
        get_app().layout.focus(text_area)

    @local_kb.add("enter")
    @local_kb.add("escape")
    def _(event):
        close_dialog()

    dlg = Dialog(
        title=f"{_copied_label(kind)}!",
        body=text_area_dialog,
        buttons=[],  # Inga knappar
        width=60,
        modal=True
    )

    # Lägg till dialogen som en overlay i floats_list
    app = get_app()
    floats_list.append(Float(content=dlg))

    # Spara gamla tangentbindningar och sätt nya
    old_key_bindings = app.key_bindings
    app.key_bindings = local_kb

    # Sätt fokus på dialogfönstret
    app.layout.focus(dlg)

#  show_popup använder en Dialog i Float, ingen extra .run()
def show_popup(title_text, body_text):
    """
    LÄMNAD tom ifall du använde denna för nåt annat. 
    Men du kan ta bort helt om du vill.
    """


# -------------------------------------------------
# Lint (#33): varningar för misstänkta namn
# -------------------------------------------------
# Reglerna nedan pekar ut namn som sannolikt är fel skrivna; de ändrar inget.
# Källor: BibTeX:s namnregler och klamrade gruppnamn (Kime2024biblatex320,
# avsnitt 2.2.1), gruppförfattare (APA2025elementslist) och suffix
# (Alexander2026apasuffix). Organisationslistan är bibbers egen heuristik, inte
# en del av någon standard: den är en sluten lista och matchas
# skiftlägeskänsligt, så att 'HE' träffas men inte personnamnet 'He'.
# Den är delad i starka ord, som inte är vanliga efternamn och räcker
# ensamma, och svaga ord, som också är efternamn (Press, Service, Board …)
# och bara flaggar med en andra signal.

_ORG_STRONG = {
    "University", "Institute", "Association", "Council", "Committee",
    "Foundation", "Ministry", "Department", "Agency", "Authority",
    "Corporation", "Division", "Organization", "Organisation",
    "Commission",
    "universitet", "Universitet", "universität", "Universität",
    "universiteit", "Universiteit", "högskola", "Högskola", "högskolan",
    "Högskolan", "verket", "Verket", "myndigheten", "Myndigheten",
    "styrelsen", "Styrelsen", "nämnden", "Nämnden", "rådet", "Rådet",
    "akademien", "Akademien", "institutet", "Institutet",
}

_ORG_WEAK = {
    "Press", "Service", "Services", "Board", "Center", "Centre", "College",
    "Group", "Office", "School", "Network", "Society", "Academy", "HE",
    "Publishing", "sällskapet", "Sällskapet",
}

# Gemena partiklar som hör till efternamnet men kan hamna sist i förnamnsdelen.
_NAME_PARTICLES = {
    "von", "van", "de", "der", "den", "du", "af", "di", "da", "la", "le",
    "zu", "ten", "ter",
}

# Partiklar som kan ha skrivits ihop med efternamnet ('vanAntwrpen').
_GLUED_PARTICLES = (
    "van", "von", "de", "der", "den", "du", "da", "di", "la", "le", "af",
    "zu", "ten", "ter",
)
_GLUED_RE = re.compile("^(" + "|".join(_GLUED_PARTICLES) + r")([A-ZÅÄÖ].*)$")


def _lint_tokens(name):
    """Namnets ord, LaTeX-avkodade (för jämförelse mot organisationslistan)."""
    return re.findall(r"[\w'.\-]+", safe_latex_to_text(name).strip())


def _name_segments(name):
    """Namnet delat vid komman på toppnivå (utanför klamrar)."""
    segs, depth, start = [], 0, 0
    for i, ch in enumerate(name):
        if ch == "{":
            depth += 1
        elif ch == "}":
            depth -= 1
        elif ch == "," and depth == 0:
            segs.append(name[start:i])
            start = i + 1
    segs.append(name[start:])
    return [s.strip() for s in segs]


def _bib_name(parts, jr):
    """BibTeX-formen av ett tolkat namn: 'Efternamn, Jr., Förnamn'.

    Byggs av namnets råa delar – LaTeX-sekvenser och klamrar orörda – så att
    förslaget kan sättas in i .bib-filen som det står: `Research \\& Development`
    får aldrig bli `Research & Development`. En ny lintkörning på förslaget
    ska vara tom."""
    family = " ".join(p.strip() for p in parts.von + parts.last)
    given = " ".join(p.strip() for p in parts.first)
    suffix = ", ".join(t.strip() for t in jr)
    out = family
    if suffix:
        out += f", {suffix}"
    if given:
        out += f", {given}"
    return out


def _particle_chunk(chunk):
    """Sant om en rå namndel är ett ensamt partikelord utan LaTeX."""
    text = chunk.strip()
    if text.startswith("{") and text.endswith("}"):
        text = text[1:-1].strip()
    return "\\" not in text and text in _NAME_PARTICLES


def _suffix_shaped(text):
    """Sant om en kommadel ser ut som ett BibTeX-suffix: Jr, Sr, II, 3rd …"""
    word = text.strip().rstrip(".").strip()
    if word.casefold() in ("jr", "sr"):
        return True
    if re.fullmatch(r"[IVX]+", word):
        return True
    return bool(re.fullmatch(r"\d+(st|nd|rd|th)", word.casefold()))


def _weak_org_signal(name, weak, given, segs):
    """Andra signal för ett svagt organisationsord (som också är ett efternamn).

    Egen heuristik: ett starkt ord till, ett bindeord (of/for/and/&), en versal
    akronym på minst två bokstäver (utom HE), eller minst tre ord utan initial.
    'HE' räknas bara i namn utan komma (Kime2024biblatex320, avsnitt 2.2.1:
    kommaformen är 'Efternamn, Förnamn')."""
    toks = _lint_tokens(name)
    if any(t in _ORG_STRONG for t in toks):
        return True
    if any(t in ("of", "for", "and", "&", "\\&") for t in toks):
        return True
    if any(re.fullmatch(r"[A-ZÅÄÖ]{2,}", t) and t != "HE" for t in toks):
        return True
    if len(toks) >= 3 and not any(re.fullmatch(r"[A-ZÅÄÖ]\.?", w) for w in given):
        return True
    return "HE" in weak and not segs[1:]


def _name_findings(name):
    """(regel, förklaring, förslag) för ett namn; tom lista utan fynd."""
    if _is_literal_name(name):
        # Ett helt klamrat namn är ett gruppnamn och skrivs som det står.
        return []
    lab = _labels()
    parts, jr = _parse_name(name)
    findings = []
    segs = _name_segments(name)
    given = [w for p in parts.first for w in safe_latex_to_text(p).split()]
    surname_words = [w for p in parts.von + parts.last
                     for w in safe_latex_to_text(p).split()]
    surname = " ".join(surname_words)

    # R1: starka organisationsord räcker ensamma; svaga ord, som också är
    # efternamn (Press, Service, Board …), kräver en andra signal.
    listed = [t for t in _lint_tokens(name) if t in _ORG_STRONG or t in _ORG_WEAK]
    if segs[1:]:
        listed = [t for t in listed if t != "HE"]
    if any(re.fullmatch(r"[A-ZÅÄÖ]\.?", w) for w in given):
        listed = []  # en initial i förnamnsdelen betyder en person
    if segs[1:] and given and surname_words == listed:
        listed = []  # 'Press, William H.': hela efternamnet är ett personnamn
    strong = [t for t in listed if t in _ORG_STRONG]
    weak = [t for t in listed if t in _ORG_WEAK]
    if strong or (weak and _weak_org_signal(name, weak, given, segs)):
        findings.append(("R1", lab["lint_r1"], "{" + name.strip() + "}"))

    if not segs[1:] and re.fullmatch(r"[A-ZÅÄÖ]\.?(-[A-Z]\.?)?", surname):
        findings.append(("R2", lab["lint_r2"], ""))

    raw = parse_single_name_into_parts(name, strict=False)
    if (list(raw.jr), list(raw.first), list(raw.last)) != (
            list(jr), list(parts.first), list(parts.last)):
        findings.append(("R3", lab["lint_r3"], _bib_name(parts, jr)))

    first_raw = list(parts.first)
    cut = len(first_raw)
    while cut > 0 and _particle_chunk(first_raw[cut - 1]):
        cut -= 1
    if cut < len(first_raw):
        fixed_parts = dataclasses.replace(
            parts, first=first_raw[:cut], von=first_raw[cut:] + list(parts.von))
        findings.append(("R5", lab["lint_r5"], _bib_name(fixed_parts, jr)))

    # Två komman är BibTeX:s jr-form när någon av de två delarna efter
    # första kommat ser ut som ett suffix; tre komman eller fler är alltid fel.
    if len(segs) >= 4 or (len(segs) == 3 and not any(_suffix_shaped(s) for s in segs[1:])):
        findings.append(("R6", lab["lint_r6"], ""))

    if any(w.endswith("-") for w in given):
        findings.append(("R7", lab["lint_r7"], ""))

    fixed = []
    for word in surname_words:
        glued = _GLUED_RE.match(word)
        fixed.extend([glued.group(1), glued.group(2)] if glued else [word])
    if fixed != surname_words:
        findings.append(("R8", lab["lint_r8"], ""))
    return findings


def lint_entries():
    """Fyndrader för alla laddade poster: (rader, antal fynd för exitkoden).

    R3 är en informationsrad och räknas inte i antalet."""
    lab = _labels()
    lines, errors = [], 0
    for key, entry in bib_data.items():
        for field in ("author", "editor"):
            raw = entry.get(field, "")
            if not raw:
                continue
            for name in _split_names(raw):
                for rule, message, suggestion in _name_findings(name):
                    line = f'{key} [{field}] "{name}" {rule}: {message}'
                    if suggestion:
                        line += " (" + lab["lint_suggestion"].format(form=suggestion) + ")"
                    lines.append(line)
                    if rule != "R3":
                        errors += 1
    return lines, errors


# -------------------------------------------------
# 9) main
# -------------------------------------------------
def main():
    try:
        _main()
    except bibber_csl.CslError as e:
        print(_render_error(e), file=sys.stderr)
        sys.exit(1)


def _main():
    global LANGUAGE, STYLE, DEBUG_MODE, VERBOSE_MODE, NO_TRANSLATION_ALL
    load_language_setting()
    args = parse_args()
    if args.lang:
        LANGUAGE = args.lang
    if args.format and args.style and args.format != args.style:
        print(_msg(f"-f {args.format} kan inte kombineras med --style {args.style}.",
                   f"-f {args.format} cannot be combined with --style {args.style}."),
              file=sys.stderr)
        sys.exit(2)
    STYLE = args.style or "apa"
    output_format = "bib" if args.format == "bib" else STYLE
    if STYLE in bibber_csl.STYLES and not bibber_csl.available():
        print(_msg(f"--style {STYLE} kräver pandoc, som inte hittades i PATH.",
                   f"--style {STYLE} requires pandoc, which was not found on PATH."),
              file=sys.stderr)
        sys.exit(2)

    # Samla nycklar från -k och --keys, i given ordning
    keys = []
    for k in args.key or []:
        # -k tar flera värden och sväljer därför en efterföljande positionell
        # .bib-fil (bibber -k KEY fil.bib); lägg den tillbaka bland query.
        if k.lower().endswith(".bib") and os.path.isfile(os.path.expanduser(k)):
            args.query.append(os.path.expanduser(k))
        elif re.search(r"[\s|]", k):
            # En citekey har aldrig blanksteg eller '|': värdet är en sökning
            # som -k (nargs="+") svalde.
            print(_msg(
                f"-k-värdet '{k}' ser ut som en sökning; en citekey har inga "
                "blanksteg eller '|'. Skriv sökningen före -k, eller använd -q.",
                f"The -k value '{k}' looks like a query; a citekey has no "
                "whitespace or '|'. Put the query before -k, or use -q."),
                file=sys.stderr)
            sys.exit(2)
        else:
            keys.append(k)
    if args.keys:
        try:
            if args.keys == "-":
                key_lines = sys.stdin.read().splitlines()
            else:
                with open(os.path.expanduser(args.keys)) as kf:
                    key_lines = kf.read().splitlines()
            for line in key_lines:
                line = line.split("#", 1)[0].strip()
                if line:
                    keys.extend(line.split())
        except OSError as e:
            if LANGUAGE == "sv":
                print(f"Kan inte läsa nyckelfil: {e}", file=sys.stderr)
            else:
                print(f"Cannot read key file: {e}", file=sys.stderr)
            sys.exit(1)
        if not keys:
            if LANGUAGE == "sv":
                print("Nyckelfilen innehöll inga nycklar.", file=sys.stderr)
            else:
                print("The key file contained no keys.", file=sys.stderr)
            sys.exit(1)
    args.key = keys or None
    if args.key_only and args.key:
        print(_msg("--key-only kan inte kombineras med -k.",
                   "--key-only cannot be combined with -k."), file=sys.stderr)
        sys.exit(2)
    if args.key_only and args.format == "bib":
        print(_msg("--key-only kan inte kombineras med -f bib.",
                   "--key-only cannot be combined with -f bib."), file=sys.stderr)
        sys.exit(2)

    if args.open and (not args.key or args.format or args.style or args.lint):
        print(_msg("--open kräver -k eller --keys och kan inte kombineras med -f, --style eller --lint.",
                   "--open needs -k or --keys and cannot be combined with -f, --style or --lint."),
              file=sys.stderr)
        sys.exit(2)

    # Översatta titlar: --no-translation stänger av alla, --no-translation-for en post.
    NO_TRANSLATION_ALL = args.no_translation
    NO_TRANSLATION_KEYS.update(k.lower() for k in args.no_translation_for or [])

    # Sätt globala flaggor
    DEBUG_MODE = args.debug
    VERBOSE_MODE = args.verbose

    # Bestäm bib-fil
    DEFAULT_BIB = default_bib_file()
    bib_file = args.bibfile

    # Kolla om query innehåller en fil (bakåtkompatibilitet)
    if not bib_file and args.query:
        for q in args.query:
            if os.path.isfile(q):
                bib_file = q
                args.query.remove(q)
                break

    if not bib_file:
        if os.path.isfile(DEFAULT_BIB):
            bib_file = DEFAULT_BIB
        else:
            # En angiven standardfil som saknas är ett konfigurationsfel; utan
            # varning skulle den senast använda filen, kanske ett annat
            # bibliotek, tyst ta dess plats.
            if DEFAULT_BIB:
                if LANGUAGE == "sv":
                    print(f"Standardfilen finns inte: {DEFAULT_BIB}", file=sys.stderr)
                else:
                    print(f"Default file not found: {DEFAULT_BIB}", file=sys.stderr)
            bf = get_last_used_file()
            if bf:
                bib_file = bf
            elif args.key or args.one or args.num:
                if LANGUAGE == "sv":
                    print("Ingen .bib-fil specad och ingen senast använd fil funnen.", file=sys.stderr)
                else:
                    print("No .bib file specified and no last used file found.", file=sys.stderr)
                sys.exit(1)

    # Ladda bib-fil
    if bib_file:
        load_bibtex(bib_file, verbose=VERBOSE_MODE)

    # Flera sökningar: -q kan upprepas, och varje sträng kan bära flera
    # sökningar åtskilda med | (#38).
    query_parts = list(args.queries or [])
    if args.query:
        query_parts.append(" ".join(args.query))
    queries = _split_queries(query_parts)
    # Listläge: -q betyder alltid en lista (även en enda -q), och | ger flera
    # sökningar. En positionell sökning utan | är oförändrad (#38, ORDER vid
    # slutronden: samma beteende för en och flera -q).
    list_mode = bool(args.queries) or len(queries) > 1
    # -k/--keys gäller en nyckellista, inte sökningar; listläge kan komma
    # både från -q och från |, så kontrollen sker efter delningen.
    if args.key and (args.queries or list_mode):
        print(_msg("Flera sökningar (-q eller |) kan inte kombineras med -k.",
                   "Several queries (-q or |) cannot be combined with -k."),
              file=sys.stderr)
        sys.exit(2)
    if list_mode and (args.one or args.num is not None):
        print(_msg("-1/-n kan inte användas i listläge (-q eller |); varje sökning ger sin bästa träff.",
                   "-1/-n cannot be used in list mode (-q or |); each query gives its best hit."),
              file=sys.stderr)
        sys.exit(2)
    if args.interactive and args.no_interactive:
        print(_msg("-i och --no-interactive kan inte kombineras.",
                   "-i and --no-interactive cannot be combined."), file=sys.stderr)
        sys.exit(2)
    if (args.interactive or args.no_interactive) and not list_mode:
        print(_msg("-i/--no-interactive kan bara användas med -q eller |.",
                   "-i/--no-interactive can only be used with -q or |."),
              file=sys.stderr)
        sys.exit(2)
    if args.interactive and not (sys.stdin.isatty() and sys.stderr.isatty()):
        print(_msg("-i kräver en terminal.", "-i requires a terminal."),
              file=sys.stderr)
        sys.exit(2)

    # Lintläge: varna för misstänkta namn, skriv inga referenser.
    if args.lint:
        if not bib_data:
            if LANGUAGE == "sv":
                print("Ingen data laddad.", file=sys.stderr)
            else:
                print("No data loaded.", file=sys.stderr)
            sys.exit(2)
        lines, errors = lint_entries()
        for line in lines:
            print(line)
        sys.exit(1 if errors else 0)

    # Listläge: en lista med bästa träff per sökning, APA-sorterad (#38).
    if list_mode:
        if not bib_data:
            print(_msg("Ingen data laddad.", "No data loaded."), file=sys.stderr)
            sys.exit(1)
        # Fråga bara när både inmatningen och prompten syns: med stderr
        # omdirigerad vore väljaren osynlig och körningen skulle blockera.
        can_ask = (sys.stdin.isatty() and sys.stderr.isatty()
                   and not args.no_interactive)
        try:
            code = search_multiple(queries, output_format, can_ask=can_ask,
                                   ask_all=args.interactive, key_only=args.key_only)
        except KeyboardInterrupt:
            print(file=sys.stderr)
            sys.exit(130)
        sys.exit(code)

    # Auto-fallback: utan TTY skulle prompt_toolkit-TUI:n crasha i asyncio.run.
    if (not sys.stdout.isatty() and not args.key and not args.one
            and args.num is None and not args.key_only):
        if LANGUAGE == "sv":
            print("Icke-TTY detekterad; använder -n5. Ange -1 eller -n N för att tysta.",
                  file=sys.stderr)
        else:
            print("Non-TTY detected; using -n5. Pass -1 or -n N to silence.",
                  file=sys.stderr)
        args.num = 5

    # Icke-interaktivt läge: -k (key lookup)
    if args.key:
        if not bib_data:
            if LANGUAGE == "sv":
                print("Ingen data laddad.", file=sys.stderr)
            else:
                print("No data loaded.", file=sys.stderr)
            sys.exit(1)

        missing = []
        found = []
        for k in args.key:
            hit = _find_entry(k)
            if hit:
                found.append(hit)
            else:
                missing.append(k)
        failed = False
        if args.open:
            for key, _entry in found:
                ok, text = open_linked_file(key)
                failed = failed or not ok
                print(text, file=sys.stdout if ok else sys.stderr)
        else:
            outputs = render_list(found, output_format)
            if outputs:
                print("\n\n".join(outputs))
        for k in missing:
            if LANGUAGE == "sv":
                print(f"Hittade ingen referens med key '{k}'.", file=sys.stderr)
            else:
                print(f"No reference found with key '{k}'.", file=sys.stderr)
        sys.exit(1 if missing or failed else 0)

    # Icke-interaktivt läge: -1/--one eller -n N
    num_results = args.num if args.num else (1 if args.one else None)
    if args.key_only and num_results is None:
        num_results = 1
    if num_results:
        if not bib_data:
            if LANGUAGE == "sv":
                print("Ingen data laddad.", file=sys.stderr)
            else:
                print("No data loaded.", file=sys.stderr)
            sys.exit(1)

        if not queries:
            if LANGUAGE == "sv":
                print("Inga söktermer angivna.", file=sys.stderr)
            else:
                print("No search terms provided.", file=sys.stderr)
            sys.exit(1)

        if args.key_only:
            output = "\n".join(get_top_search_keys(queries, limit=num_results))
        else:
            output = get_top_search_results(queries, output_format, limit=num_results)
        if output:
            print(output)
            sys.exit(0)
        else:
            if LANGUAGE == "sv":
                print("Inga träffar.", file=sys.stderr)
            else:
                print("No results found.", file=sys.stderr)
            sys.exit(1)

    # Interaktivt läge (default)
    if queries and bib_data:
        search_entries(queries[0])

    interactive_shell()


if __name__ == "__main__":
    main()
