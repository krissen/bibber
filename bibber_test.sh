#!/usr/bin/env bash
# Testsvit för bibber.py: APA 7-formatering (sv/en), crossref-arv, författningar, titleaddon, rapporter,
# flera nycklar (-k, --keys), flera .bib-filer (-b), standardfilen, översatta titlar och --version.
#
# Användning: ./bibber_test.sh [sökväg/till/bibber.py]
# Tolken är repots venv (.venv/bin/python); BIBBER_PYTHON väljer en annan.
# Tillstånd isoleras: BIBBER_CACHE_DIR pekar på en mktemp-katalog, så
# cache, lang.json och last_used_bibfile.json i ~/.cache/bibber rörs inte.
set -u

ROOT="$(cd "$(dirname "$0")" && pwd)"
BIBBER="${1:-$ROOT/bibber.py}"
PY="${BIBBER_PYTHON:-$ROOT/.venv/bin/python}"
if [ ! -x "$PY" ]; then
    echo "Hittar ingen Python-tolk: $PY (skapa venv: python3 -m venv .venv && .venv/bin/pip install -e .)" >&2
    exit 2
fi
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
export BIBBER_CACHE_DIR="$TMP/cache"
mkdir -p "$BIBBER_CACHE_DIR"
# Standardfilen får inte komma från användarens miljö eller config.
unset BIBBER_BIB
export XDG_CONFIG_HOME="$TMP/config"

PASS=0
FAIL=0

check() { # namn, förväntat, faktiskt
    if [ "$2" = "$3" ]; then
        PASS=$((PASS + 1))
    else
        FAIL=$((FAIL + 1))
        printf 'FAIL %s\n  väntat: %s\n  fick:   %s\n' "$1" "$2" "$3"
    fi
}

contains() { # namn, nål, höstack
    case "$3" in
        *"$2"*) PASS=$((PASS + 1)) ;;
        *) FAIL=$((FAIL + 1)); printf 'FAIL %s\n  saknar: %s\n  i:      %s\n' "$1" "$2" "$3" ;;
    esac
}

lacks() { # namn, nål, höstack
    case "$3" in
        *"$2"*) FAIL=$((FAIL + 1)); printf 'FAIL %s\n  ska sakna: %s\n  i:         %s\n' "$1" "$2" "$3" ;;
        *) PASS=$((PASS + 1)) ;;
    esac
}

cat > "$TMP/main.bib" <<'EOF'
@book{Bok2007,
  editor = {Bakker, Cok and Heimbrock, Hans-Günter},
  title = {Researching RE teachers},
  subtitle = {RE teachers as researchers},
  location = {Münster},
  publisher = {Waxmann},
  doi = {10.1000/bok},
  year = {2007}
}
@book{Volym2026,
  editor = {Aschim, Anders},
  title = {Minorities, migration, and religion},
  publisher = {Waxmann},
  series = {Religious diversity and education in Europe},
  edition = {3},
  note = {Open access, CC BY-NC 4.0},
  addendum = {Bokens tillägg},
  isbn = {978-3-8188-0139-7},
  rights = {CC BY-NC 4.0},
  year = {2026}
}
@incollection{KapUtanNote,
  author = {Schweitzer, Friedrich},
  crossref = {Volym2026},
  title = {Conclusions},
  pages = {357-379}
}
@incollection{KapMedNote,
  author = {Schweitzer, Friedrich},
  crossref = {Volym2026},
  title = {Introduction},
  note = {Kapitlets egen anmärkning},
  pages = {1-5}
}
@book{Mono1986,
  author = {Hartman, Sven G.},
  title = {Barns tankar om livet},
  publisher = {Natur och Kultur},
  note = {Bokens not},
  year = {1986}
}
@inbook{Mono1986kap3,
  crossref = {Mono1986},
  title = {Livsfrågor},
  pages = {40-60}
}
@incollection{Kap2007,
  author = {Fancourt, Nigel},
  crossref = {Bok2007},
  title = {The dialogical teacher: should teachers express their commitments?},
  pages = {53-67},
  year = {2007}
}
@book{Red2011,
  editor = {Löfstedt, Malin},
  title = {Religionsdidaktik: mångfald, livsfrågor och etik i skolan},
  location = {Lund},
  publisher = {Studentlitteratur},
  edition = {2},
  year = {2011}
}
@incollection{Kap2011,
  author = {Hartman, Sven G.},
  crossref = {red2011},
  pages = {19--34},
  title = {Perspektiv på skolans religionsundervisning},
  year = {2011}
}
@phdthesis{Lic2015,
  author = {Karlsson, Anders},
  institution = {Karlstads universitet},
  school = {Fakulteten för humaniora och samhällsvetenskap, Pedagogiskt arbete},
  location = {Karlstad},
  title = {Vilket religionskunskapsämne? Ämneskonstruktioner i centrum},
  type = {Licentiatuppsats},
  year = {2015}
}
@phdthesis{Dr2021,
  author = {Jahnke, Fredrik},
  school = {Södertörn University, The Study of Religions},
  publisher = {Södertörns högskola},
  title = {Toleransens altare},
  year = {2021}
}
@phdthesis{Campus1999,
  author = {Campus, Carl},
  school = {University of California, Berkeley},
  title = {Om campus},
  year = {1999}
}
@phdthesis{Enhet2010,
  author = {Enhet, Eva},
  school = {Göteborgs universitet, Department of Literature, History of Ideas, and Religion},
  title = {Om enheter},
  year = {2010}
}
@book{Volym2,
  crossref = {Bok2007},
  volume = {2},
  year = {2008}
}
@misc{Handl2017,
  author = {Gunnarsson Payne, Jenny},
  institution = {Södertörn University, Ethnology},
  publisher = {Studentlitteratur},
  location = {Lund},
  title = {Tillämpad kulturteori: lärarhandledning},
  year = {2017}
}
@misc{Uppsats2022,
  author = {Rist, Marcus},
  school = {Uppsala universitet},
  type = {Kandidatuppsats},
  title = {Ett temporärt tempel},
  year = {2022}
}
@incollection{Datum2009,
  author = {Datum, Dan},
  crossref = {Bok2007},
  date = {2009-05-01},
  title = {Senare kapitel},
  year = {}
}
@inproceedings{Konf2025,
  author = {Reimers, Eva},
  booktitle = {Religionsvetarmötet 2025},
  pages = {3-9},
  title = {Mer eller mindre religion?},
  year = {2025}
}
@online{Webb2013,
  author = {Osbeck, Christina},
  organization = {Skolverket},
  title = {Olika didaktiker},
  note = {Arkiverad kopia},
  url = {https://example.org/a},
  urldate = {2021-01-20},
  year = {2013}
}
@article{Utanvol2018,
  author = {Niemi, Kristian},
  journal = {Nordidactica},
  number = {2},
  pages = {1–22},
  title = {Religionsvetenskapliga tröskelbegrepp},
  year = {2018}
}
@article{Amp2026,
  author = {Jahnke, Fredrik},
  journal = {Religion \& Livsfrågor},
  volume = {58},
  number = {2},
  pages = {4--6},
  title = {En ämnesplan blir till},
  subtitle = {om arbetet med Gy25},
  year = {2026}
}
@article{Fraga2016,
  author = {Dalevi, Sören and Niemi, Kristian},
  journal = {Usuteaduslik Ajakiri},
  volume = {69},
  number = {1},
  pages = {62--78},
  title = {RE didactics in Sweden -- defined by the national curriculum?},
  subtitle = {discussing didactics of RE},
  year = {2016}
}
@book{Org2025,
  author = {{Skolverket}},
  title = {Ämnesplan i religionskunskap},
  publisher = {Skolverket},
  location = {Stockholm},
  year = {2025}
}
@book{Delad2000,
  author = {Huvud, Anna},
  title = {Från huvudfilen},
  publisher = {Förlag},
  year = {2000}
}
@www{KollKomma,
  author = {{Karlstads universitet, rektorsbeslut}},
  organization = {Karlstads universitet},
  title = {Examensordning},
  year = {2021}
}
@www{KollUtgivare,
  author = {{Karlstads universitet}},
  organization = {Karlstads universitet},
  title = {Examensordning},
  url = {https://example.org/e},
  year = {2021}
}
@www{KollAnnanOrg,
  author = {{Karlstads universitet}},
  organization = {Skolverket},
  title = {Examensordning},
  year = {2021}
}
@misc{KollInst,
  author = {{Skolverket}},
  institution = {Skolverket},
  title = {Rapport},
  year = {2020}
}
@misc{KollMiscUtgivare,
  author = {{Skolverket}},
  publisher = {Skolverket},
  title = {Rapport},
  year = {2020}
}
@book{KollBokAnnan,
  author = {{Skolverket}},
  publisher = {Norstedts},
  title = {Bok},
  year = {2020}
}
@book{KollSkiftlage,
  author = {{Skolverket}},
  publisher = {SKOLVERKET},
  title = {Bok},
  year = {2020}
}
@book{KollOinklamrad,
  author = {Skolverket},
  publisher = {Skolverket},
  title = {Bok},
  year = {2020}
}
@book{KollOch,
  author = {{Svenska kyrkan and Skolverket}},
  publisher = {Verbum},
  title = {Bok},
  year = {2020}
}
@book{KollFlera,
  author = {Niemi, Kristian and {Karlstads universitet, rektorsbeslut} and Hartman, Sven G.},
  publisher = {Karlstads universitet},
  title = {Bok},
  year = {2020}
}
@book{KollPerson,
  author = {Efternamn, Förnamn},
  publisher = {Efternamn, Förnamn},
  title = {Bok},
  year = {2020}
}
@book{KollDelklamrad,
  author = {{von Neumann}, John},
  publisher = {Förlag},
  title = {Bok},
  year = {2020}
}
@book{KollRed,
  editor = {{Skolverket, enheten} and {Karlstads universitet}},
  publisher = {Skolverket, enheten},
  title = {Antologi},
  year = {2020}
}
@book{KollEnRed,
  editor = {{Skolverket}},
  publisher = {Skolverket},
  title = {Antologi},
  year = {2020}
}
@incollection{KollKap,
  author = {{Skolverket}},
  editor = {{Karlstads universitet, rektorsbeslut} and Niemi, Kristian},
  booktitle = {Antologi},
  publisher = {Skolverket},
  title = {Kapitel},
  year = {2020}
}
@incollection{KollKapRedUtg,
  author = {Niemi, Kristian},
  editor = {{Skolverket}},
  booktitle = {Antologi},
  publisher = {Skolverket},
  title = {Kapitel},
  year = {2020}
}
@inbook{KollInbook,
  author = {{Skolverket}},
  booktitle = {Antologi},
  publisher = {Skolverket},
  title = {Kapitel},
  year = {2020}
}
@inproceedings{KollKonf,
  author = {{Skolverket}},
  booktitle = {Konferens},
  publisher = {Skolverket},
  title = {Bidrag},
  year = {2020}
}
@techreport{KollRapport,
  author = {{Skolverket}},
  publisher = {Skolverket},
  title = {Rapport},
  year = {2020}
}
EOF

cat > "$TMP/lokal.bib" <<'EOF'
@book{Delad2000,
  author = {Huvud, Anna},
  title = {Från lokala filen},
  publisher = {Förlag},
  year = {2000}
}
@incollection{LokalKap,
  author = {Lokal, Lena},
  crossref = {Bok2007},
  title = {Lokalt kapitel},
  pages = {1-2},
  year = {2007}
}
EOF

run() { "$PY" "$BIBBER" -b "$TMP/main.bib" "$@" 2>/dev/null; }

# --- Kapitel med crossref: arv, ort bort, redaktörer förnamn först, tankstreck
out="$(run --lang sv -k Kap2007)"
check "kapitel sv" \
    "Fancourt, N. (2007). The dialogical teacher: Should teachers express their commitments? I C. Bakker & H.-G. Heimbrock (Red.), *Researching RE teachers: RE teachers as researchers* (s. 53–67). Waxmann." \
    "$out"
lacks "kapitel ärver inte bokens DOI" "doi.org" "$out"
lacks "ingen ort" "Münster" "$out"

out="$(run --lang en -k Kap2007)"
contains "kapitel en" "In C. Bakker & H.-G. Heimbrock (Eds.), *Researching RE teachers: RE teachers as researchers* (pp. 53–67). Waxmann." "$out"

# --- Kapitel ärver inte bokens note/addendum/isbn, men väl år, redaktör, förlag, upplaga
out="$(run --lang sv -k KapUtanNote)"
check "kapitel utan egen note" \
    "Schweitzer, F. (2026). Conclusions. I A. Aschim (Red.), *Minorities, migration, and religion* (3 uppl., s. 357–379). Waxmann." \
    "$out"
out="$(run --lang sv -k KapMedNote)"
lacks "kapitlets egen note skrivs inte ut" "anmärkning" "$out"
lacks "inte bokens note" "Open access" "$out"
out="$(run -f bib -k KapUtanNote)"
lacks "isbn ärvs inte" "isbn" "$out"
lacks "rights ärvs inte" "rights" "$out"
contains "series ärvs" "series = {Religious diversity and education in Europe}" "$out"

# --- @inbook i en monografi ärver bokens författare, inte dess not
out="$(run --lang sv -k Mono1986kap3)"
check "inbook ärver författare" \
    "Hartman, S. G. (1986). Livsfrågor. I *Barns tankar om livet* (s. 40–60). Natur och Kultur." \
    "$out"

# --- crossref skiftlägesokänslig, upplaga i samma parentes som sidor
out="$(run --lang sv -k Kap2011)"
check "kapitel med upplaga" \
    "Hartman, S. G. (2011). Perspektiv på skolans religionsundervisning. I M. Löfstedt (Red.), *Religionsdidaktik: Mångfald, livsfrågor och etik i skolan* (2 uppl., s. 19–34). Studentlitteratur." \
    "$out"

# --- Bok som crossrefar en bok ärver titeln, flyttar den inte till booktitle
out="$(run --lang sv -k Volym2)"
contains "bok-till-bok ärver titel" "*Researching RE teachers: RE teachers as researchers*" "$out"
lacks "bok-till-bok inte Untitled" "Untitled" "$out"

# --- Redaktör som författare, versal efter kolon, ingen ort
out="$(run --lang sv -k Red2011)"
check "redigerad bok" \
    "Löfstedt, M. (Red.). (2011). *Religionsdidaktik: Mångfald, livsfrågor och etik i skolan* (2 uppl.). Studentlitteratur." \
    "$out"
out="$(run --lang en -k Red2011)"
contains "redigerad bok en" "Löfstedt, M. (Ed.). (2011)." "$out"
contains "upplaga en" "(2nd ed.)" "$out"

# --- Avhandling: type styr, lärosätet en gång, ?-titel utan extra punkt
out="$(run --lang sv -k Lic2015)"
check "licentiatuppsats" \
    "Karlsson, A. (2015). *Vilket religionskunskapsämne? Ämneskonstruktioner i centrum* [Licentiatuppsats, Karlstads universitet]." \
    "$out"
out="$(run --lang sv -k Dr2021)"
check "doktorsavhandling, lärosäte ur kommafält" \
    "Jahnke, F. (2021). *Toleransens altare* [Doktorsavhandling, Södertörn University]." \
    "$out"
out="$(run --lang en -k Dr2021)"
contains "doktorsavhandling en" "[Doctoral dissertation, Södertörn University]" "$out"

out="$(run --lang en -k Campus1999)"
contains "campus behålls" "[Doctoral dissertation, University of California, Berkeley]" "$out"
out="$(run --lang sv -k Enhet2010)"
contains "enhet släpps" "[Doktorsavhandling, Göteborgs universitet]." "$out"

# --- @misc med lärosäte men utan type är ingen avhandling; förlaget står kvar
out="$(run --lang sv -k Handl2017)"
check "misc utan type" \
    "Gunnarsson Payne, J. (2017). *Tillämpad kulturteori: Lärarhandledning*. Södertörn University, Ethnology. Studentlitteratur." \
    "$out"
out="$(run --lang sv -k Uppsats2022)"
check "misc med type" "Rist, M. (2022). *Ett temporärt tempel* [Kandidatuppsats, Uppsala universitet]." "$out"

# --- Barnets date skuggas inte av förälderns year
out="$(run --lang sv -k Datum2009)"
contains "barnets datum" "Datum, D. (2009)." "$out"

# --- inproceedings, ?-titel utan extra punkt
out="$(run --lang sv -k Konf2025)"
check "inproceedings" "Reimers, E. (2025). Mer eller mindre religion? I *Religionsvetarmötet 2025* (s. 3–9)." "$out"

# --- online: anmärkning före länken, länken sist
out="$(run --lang sv -k Webb2013)"
check "online" "Osbeck, C. (2013). *Olika didaktiker*. Skolverket. https://example.org/a" "$out"

# --- Tidskrift utan volym
out="$(run --lang sv -k Utanvol2018)"
check "tidskrift utan volym" \
    "Niemi, K. (2018). Religionsvetenskapliga tröskelbegrepp. *Nordidactica*, (2), 1–22." \
    "$out"

# --- \& avkodas, subtitle, versal efter kolon
out="$(run --lang sv -k Amp2026)"
check "ampersand och undertitel" \
    "Jahnke, F. (2026). En ämnesplan blir till: Om arbetet med Gy25. *Religion & Livsfrågor*, *58*(2), 4–6." \
    "$out"

# --- Titel som slutar på ? följs av undertitel utan kolon; två författare med komma före &
out="$(run --lang sv -k Fraga2016)"
check "frågetitel med undertitel" \
    "Dalevi, S., & Niemi, K. (2016). RE didactics in Sweden – defined by the national curriculum? Discussing didactics of RE. *Usuteaduslik Ajakiri*, *69*(1), 62–78." \
    "$out"

# --- Organisation som författare får punkt
out="$(run --lang sv -k Org2025)"
check "organisation" "Skolverket. (2025). *Ämnesplan i religionskunskap*." "$out"

# --- Flera nycklar: given ordning, ett stycke per referens
out="$(run --lang sv -k Org2025 Utanvol2018)"
expected="$(printf '%s\n\n%s' \
    "Skolverket. (2025). *Ämnesplan i religionskunskap*." \
    "Niemi, K. (2018). Religionsvetenskapliga tröskelbegrepp. *Nordidactica*, (2), 1–22.")"
check "flera -k i ordning" "$expected" "$out"
out="$(run --lang sv -k Org2025 -k Utanvol2018)"
check "upprepad -k samlas i ordning" "$expected" "$out"

# --- Saknad nyckel: övriga skrivs, exit 1, varning på stderr
"$PY" "$BIBBER" -b "$TMP/main.bib" --lang sv -k Org2025 Finnsinte >"$TMP/o" 2>"$TMP/e"
rc=$?
check "saknad nyckel exit" "1" "$rc"
check "saknad nyckel stdout" "Skolverket. (2025). *Ämnesplan i religionskunskap*." "$(cat "$TMP/o")"
contains "saknad nyckel stderr" "Finnsinte" "$(cat "$TMP/e")"

# --- --keys: fil med kommentarer och tomma rader; '-' läser stdin
printf '# litteraturlista\nUtanvol2018\n\nOrg2025  # organisation\n' > "$TMP/keys.txt"
out="$(run --lang sv --keys "$TMP/keys.txt")"
expected="$(printf '%s\n\n%s' \
    "Niemi, K. (2018). Religionsvetenskapliga tröskelbegrepp. *Nordidactica*, (2), 1–22." \
    "Skolverket. (2025). *Ämnesplan i religionskunskap*.")"
check "--keys fil" "$expected" "$out"
out="$(printf 'Org2025\n' | "$PY" "$BIBBER" -b "$TMP/main.bib" --lang sv --keys - 2>/dev/null)"
check "--keys stdin" "Skolverket. (2025). *Ämnesplan i religionskunskap*." "$out"

# --- Flera -b: första filen vinner, crossref över filgränsen
out="$("$PY" "$BIBBER" -b "$TMP/lokal.bib" -b "$TMP/main.bib" --lang sv -k Delad2000 2>/dev/null)"
contains "lokal fil vinner" "Från lokala filen" "$out"
out="$("$PY" "$BIBBER" -b "$TMP/main.bib" -b "$TMP/lokal.bib" --lang sv -k Delad2000 2>/dev/null)"
contains "ordningen styr" "Från huvudfilen" "$out"
out="$("$PY" "$BIBBER" -b "$TMP/lokal.bib" -b "$TMP/main.bib" --lang sv -k LokalKap 2>/dev/null)"
contains "crossref över filer" "I C. Bakker & H.-G. Heimbrock (Red.), *Researching RE teachers: RE teachers as researchers* (s. 1–2). Waxmann." "$out"

# --- Positionell .bib-fil efter -k sväljs inte som nyckel
out="$("$PY" "$BIBBER" --lang sv -k Org2025 "$TMP/main.bib" 2>/dev/null)"
check "-k KEY fil.bib" "Skolverket. (2025). *Ämnesplan i religionskunskap*." "$out"

# --- Sökning -n1 ger APA-referens
out="$(run --lang sv -n1 Toleransens altare)"
contains "-n1 sökning" "*Toleransens altare* [Doktorsavhandling, Södertörn University]." "$out"

# --- En citerad sökning delas på blanksteg (#38): samma träff som separata ord
out="$(run --lang sv -n1 "Jahnke 2021 Toleransens")"
contains "citerad sökning delas på blanksteg" \
    "*Toleransens altare* [Doktorsavhandling, Södertörn University]." "$out"

# --- Positionella argument som delas av en flagga (#3)
exp="*Toleransens altare* [Doktorsavhandling, Södertörn University]."
out="$("$PY" "$BIBBER" --lang sv "$TMP/main.bib" -n1 Toleransens altare 2>/dev/null)"
contains "fil.bib -n1 term" "$exp" "$out"
out="$("$PY" "$BIBBER" --lang sv -n1 "$TMP/main.bib" Toleransens altare 2>/dev/null)"
contains "-n1 fil.bib term" "$exp" "$out"
out="$("$PY" "$BIBBER" --lang sv Toleransens -b "$TMP/main.bib" -n1 altare 2>/dev/null)"
contains "term -b fil.bib -n1 term" "$exp" "$out"
out="$("$PY" "$BIBBER" --lang sv "$TMP/main.bib" -k Org2025 2>/dev/null)"
check "fil.bib -k KEY" "Skolverket. (2025). *Ämnesplan i religionskunskap*." "$out"

# --- Standardfilen utan -b: $BIBBER_BIB, sedan $XDG_CONFIG_HOME/bibber/default_bib
out="$(BIBBER_BIB="$TMP/lokal.bib" "$PY" "$BIBBER" --lang sv -k Delad2000 2>/dev/null)"
contains "standardfil: BIBBER_BIB" "Från lokala filen" "$out"
mkdir -p "$XDG_CONFIG_HOME/bibber"
printf '# kommentar\n\n%s\n' "$TMP/main.bib" > "$XDG_CONFIG_HOME/bibber/default_bib"
out="$("$PY" "$BIBBER" --lang sv -k Delad2000 2>/dev/null)"
contains "standardfil: config, kommentar och tom rad hoppas över" "Från huvudfilen" "$out"
out="$(BIBBER_BIB="$TMP/lokal.bib" "$PY" "$BIBBER" --lang sv -k Delad2000 2>/dev/null)"
contains "standardfil: BIBBER_BIB före config" "Från lokala filen" "$out"
"$PY" "$BIBBER" --lang sv -k Delad2000 >/dev/null 2>"$TMP/e"
check "standardfil: ingen varning när den finns" "" "$(cat "$TMP/e")"
BIBBER_BIB="$TMP/saknas.bib" "$PY" "$BIBBER" --lang sv -k Delad2000 >/dev/null 2>"$TMP/e"
contains "standardfil: varning när den saknas" "Standardfilen finns inte: $TMP/saknas.bib" "$(cat "$TMP/e")"
rm "$XDG_CONFIG_HOME/bibber/default_bib"

# --- Cachen följer skriptet: en ändrad kopia av bibber.py läser inte den gamla cachen
# (egen cachekatalog, så att gallringen inte påverkar räkningen)
mkdir -p "$TMP/cache-script"
cp "$BIBBER" "$TMP/bibber_copy.py"
BIBBER_CACHE_DIR="$TMP/cache-script" "$PY" "$TMP/bibber_copy.py" -b "$TMP/main.bib" -k Org2025 >/dev/null 2>&1
printf '\n# ändrad\n' >> "$TMP/bibber_copy.py"
BIBBER_CACHE_DIR="$TMP/cache-script" "$PY" "$TMP/bibber_copy.py" -b "$TMP/main.bib" -k Org2025 >/dev/null 2>&1
n="$(ls "$TMP/cache-script" | grep -cE '^[0-9a-f]{32}\.json$')"
check "ny cache när skriptet ändras" "2" "$n"

# --- En läsning per fil: md5 och parsning på samma innehåll. Simulerar att
# kallor.bib skrivs om direkt efter första läsningen; posterna ska då komma
# från det innehåll som cachenyckeln räknades på, inte från det nya.
mkdir -p "$TMP/cache-race"
printf '@book{Gammal2000, title = {T}, year = {2000}}\n' > "$TMP/race.bib"
out="$(BIBBER_CACHE_DIR="$TMP/cache-race" "$PY" - "$(dirname "$BIBBER")" "$TMP/race.bib" <<'PYEOF' 2>&1
import builtins, io, sys
sys.path.insert(0, sys.argv[1])
import bibber
bib = sys.argv[2]
real_open = builtins.open
state = {"done": False}
def racing_open(file, mode="r", *a, **kw):
    if not state["done"] and str(file) == bib:
        state["done"] = True
        with real_open(file, "rb") as f:
            old = f.read()
        with real_open(file, "w") as f:
            f.write("@book{Ny2001, title = {T}, year = {2001}}\n")
        return io.BytesIO(old) if "b" in mode else io.StringIO(old.decode())
    return real_open(file, mode, *a, **kw)
builtins.open = racing_open
bibber.load_bibtex(bib, verbose=False)
builtins.open = real_open
print(" ".join(sorted(bibber.bib_data)))
PYEOF
)"
check "cache: nyckel och poster från samma läsning" "Gammal2000" "$out"
check "cache: ingen tmp-fil kvar" "0" "$(ls "$TMP/cache-race" | grep -c '\.tmp$')"

# --- Gallring: högst fem cachefiler, lang/last_used står kvar
for i in 1 2 3 4 5 6 7; do
    printf '@book{G%s, title = {T}, year = {2000}}\n' "$i" > "$TMP/g$i.bib"
    "$PY" "$BIBBER" -b "$TMP/g$i.bib" -k "G$i" >/dev/null 2>&1
done
n="$(ls "$BIBBER_CACHE_DIR" | grep -cE '^[0-9a-f]{32}\.json$')"
check "cache gallras till fem" "5" "$n"
check "last_used står kvar" "yes" "$([ -e "$BIBBER_CACHE_DIR/last_used_bibfile.json" ] && echo yes || echo no)"

# --- Gallring: en tmp-fil från en avbruten skrivning tas bort när den är gammal,
# men inte en färsk, som kan vara en annan process pågående skrivning (#15)
mkdir -p "$TMP/cache-tmp"
old_tmp="$TMP/cache-tmp/0123456789abcdef0123456789abcdef.json.4242.tmp"
new_tmp="$TMP/cache-tmp/fedcba9876543210fedcba9876543210.json.4343.tmp"
: > "$old_tmp"
: > "$new_tmp"
touch -t 202001010000 "$old_tmp"
printf '@book{Tmp1, title = {T}, year = {2000}}\n' > "$TMP/tmp1.bib"
BIBBER_CACHE_DIR="$TMP/cache-tmp" "$PY" "$BIBBER" -b "$TMP/tmp1.bib" -k Tmp1 >/dev/null 2>&1
check "cache: gammal tmp-fil gallras" "no" "$([ -e "$old_tmp" ] && echo yes || echo no)"
check "cache: färsk tmp-fil står kvar" "yes" "$([ -e "$new_tmp" ] && echo yes || echo no)"

# --- --lang sparas inte
check "--lang sparas inte" "no" "$([ -e "$BIBBER_CACHE_DIR/lang.json" ] && echo yes || echo no)"

# --- -f bib orörd av APA-ändringarna
out="$(run -f bib -k Amp2026)"
contains "bib-format" 'journal = {Religion \& Livsfrågor},' "$out"

# --- Kollektiv författare: ett klamrat namn delas inte och initialförkortas inte
out="$(run --lang sv -k KollKomma)"
check "klamrat namn med komma" \
    "Karlstads universitet, rektorsbeslut. (2021). *Examensordning*. Karlstads universitet." \
    "$out"
out="$(run --lang sv -k KollOch)"
check "klamrat namn med and" "Svenska kyrkan and Skolverket. (2020). *Bok*. Verbum." "$out"
out="$(run --lang sv -k KollFlera)"
check "kollektiv bland personer" \
    "Niemi, K., Karlstads universitet, rektorsbeslut, & Hartman, S. G. (2020). *Bok*. Karlstads universitet." \
    "$out"
out="$(run --lang sv -k KollDelklamrad)"
contains "delklamrad person" "von Neumann, J. (2020)." "$out"
out="$(run --lang sv -k Utanvol2018)"
contains "person med komma" "Niemi, K. (2018)." "$out"

# --- Antal redaktörer räknas med klamrarna i behåll
out="$(run --lang sv -k KollRed)"
check "kollektiva redaktörer" \
    "Skolverket, enheten, & Karlstads universitet (Red.). (2020). *Antologi*. Skolverket, enheten." \
    "$out"
out="$(run --lang sv -k KollKap)"
check "kollektiv kapitelredaktör, utgivaren står kvar" \
    "Skolverket. (2020). Kapitel. I Karlstads universitet, rektorsbeslut & K. Niemi (Red.), *Antologi*. Skolverket." \
    "$out"
out="$(run --lang sv -k KollKapRedUtg)"
check "kapitel: redaktör = utgivare" \
    "Niemi, K. (2020). Kapitel. I Skolverket (Red.), *Antologi*." "$out"
out="$(run --lang sv -k KollInbook)"
check "inbook utan redaktör: författare = utgivare" \
    "Skolverket. (2020). Kapitel. I *Antologi*." "$out"

# --- Utgivaren utelämnas när den är författaren, i alla grenar som skriver ut den
out="$(run --lang sv -k KollUtgivare)"
check "organization = författare" \
    "Karlstads universitet. (2021). *Examensordning*. https://example.org/e" "$out"
out="$(run --lang sv -k KollAnnanOrg)"
check "organization ≠ författare" \
    "Karlstads universitet. (2021). *Examensordning*. Skolverket." "$out"
out="$(run --lang sv -k KollInst)"
check "institution = författare" "Skolverket. (2020). *Rapport*." "$out"
out="$(run --lang sv -k KollMiscUtgivare)"
check "misc publisher = författare" "Skolverket. (2020). *Rapport*." "$out"
out="$(run --lang sv -k KollBokAnnan)"
check "publisher ≠ författare" "Skolverket. (2020). *Bok*. Norstedts." "$out"
out="$(run --lang sv -k KollSkiftlage)"
check "jämförelsen skiftlägesokänslig" "Skolverket. (2020). *Bok*." "$out"
out="$(run --lang sv -k KollOinklamrad)"
check "oklamrad organisation = utgivare" "Skolverket. (2020). *Bok*." "$out"
out="$(run --lang sv -k KollEnRed)"
check "redaktör = utgivare" "Skolverket (Red.). (2020). *Antologi*." "$out"
out="$(run --lang sv -k KollKonf)"
check "inproceedings utgivare = författare" "Skolverket. (2020). Bidrag. I *Konferens*." "$out"
out="$(run --lang sv -k KollRapport)"
check "rapport: utgivare = författare, kursiv titel" "Skolverket. (2020). *Rapport*." "$out"
out="$(run --lang sv -k KollPerson)"
contains "person lika med utgivare: Efternamn, F." "Efternamn, F. (2020). *Bok*." "$out"

# --- Listvyns kortform använder samma namnuppdelning (ingen CLI-väg utan TUI)
out="$("$PY" - "$BIBBER" <<'PY'
import importlib.machinery, importlib.util, sys
loader = importlib.machinery.SourceFileLoader("bibber", sys.argv[1])
spec = importlib.util.spec_from_loader("bibber", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
print(m.parse_authors_for_compact({"author": "{Karlstads universitet, rektorsbeslut} and Niemi, Kristian"}))
print(m._split_names("Foo} and Bar, Baz"))
print(m.parse_authors_for_compact({"author": "Jane Doe and van Beethoven, Ludwig"}))
print(m.parse_authors_for_compact({"author": "Doe, Jane and others"}))
print(m.parse_authors_for_compact({"author": "Doe, Jr, Jane"}))
print(m.parse_authors_for_compact({"author": "Jane Doe, Jr"}))
print(m.parse_authors_for_compact({"author": "Doe, III, Jane"}))
print(m.parse_authors_for_compact({"author": "bell hooks"}))
PY
)"
check "kortform" "$(printf '%s\n%s\n%s\n%s\n%s\n%s\n%s\n%s' "Karlstads universitet, rektorsbeslut; Niemi K" "['Foo}', 'Bar, Baz']" "Doe J; van Beethoven L" "Doe J et al." "Doe J, Jr." "Doe J, Jr." "Doe J, III" "hooks b")" "$out"

# --- @article med crossref till @periodical: tidskriftsnamn, bara vitlistade fält
cat > "$TMP/period.bib" <<'EOF2'
@periodical{Nr2016,
  title = {Tidskrift för läraryrket},
  subtitle = {Undertitel för numret},
  year = {2016},
  volume = {5},
  number = {2},
  issn = {1234-5678},
  editor = {Åkesson, Östen},
  note = {Anmärkning om numret},
  series = {Serie},
  publisher = {Förlaget},
  keywords = {nyckelord},
  doi = {10.1000/nummer},
  file = {:nr.pdf:PDF},
  pdfpageoffset = {7}
}
@article{BidragA2016,
  author = {Öberg, Åsa},
  title = {Räkna på lärare},
  pages = {12-34},
  crossref = {Nr2016}
}
@article{BidragB2016,
  author = {Ström, Ärlig},
  title = {Skriva för skolan},
  pages = {35-50},
  crossref = {Nr2016}
}
@article{Annat2016,
  author = {Öberg, Åsa},
  title = {Artikel i bok},
  pages = {1-2},
  crossref = {Bok2007}
}
@article{EgenJournal,
  author = {Öberg, Åsa},
  title = {Med eget journal},
  journal = {Egen tidskrift},
  pages = {1-2},
  crossref = {Nr2016}
}
@article{EgenJournaltitle,
  author = {Öberg, Åsa},
  title = {Med eget journaltitle},
  journaltitle = {Egen tidskrift 2},
  pages = {3-4},
  crossref = {Nr2016}
}
EOF2
prun() { "$PY" "$BIBBER" -b "$TMP/period.bib" -b "$TMP/main.bib" "$@" 2>/dev/null; }
out="$(prun --lang sv -k BidragA2016)"
check "artikel i periodical sv" \
    "Öberg, Å. (2016). Räkna på lärare. *Tidskrift för läraryrket*, *5*(2), 12–34." \
    "$out"
out="$(prun --lang sv -k BidragB2016)"
check "artikel i periodical nr 2" \
    "Ström, Ä. (2016). Skriva för skolan. *Tidskrift för läraryrket*, *5*(2), 35–50." \
    "$out"
out="$(prun --lang sv -k BidragA2016)"
lacks "ingen redaktör" "Red." "$out"
lacks "ingen note" "Anmärkning" "$out"
lacks "ingen doi" "doi.org" "$out"
out="$(prun -f bib -k BidragA2016)"
contains "bib: journaltitle" "journaltitle = {Tidskrift för läraryrket}" "$out"
for f in editor note series publisher keywords doi file pdfpageoffset; do
    lacks "bib: $f ärvs inte" "$f =" "$out"
done
out="$(prun -f bib -k EgenJournal)"
contains "eget journal behålls" "journal = {Egen tidskrift}" "$out"
lacks "eget journal: ingen journaltitle från numret" "journaltitle" "$out"
lacks "eget journal: ingen journalsubtitle" "journalsubtitle" "$out"
out="$(prun --lang sv -k EgenJournal)"
contains "eget journal i apa" "*Egen tidskrift*, *5*(2), 1–2." "$out"
lacks "eget journal: numrets namn syns inte" "läraryrket" "$out"
out="$(prun -f bib -k EgenJournaltitle)"
contains "eget journaltitle behålls" "journaltitle = {Egen tidskrift 2}" "$out"
lacks "eget journaltitle: inget journal från numret" "journal = " "$out"
out="$(prun --lang sv -k EgenJournaltitle)"
contains "eget journaltitle i apa" "*Egen tidskrift 2*, *5*(2), 3–4." "$out"
out="$(prun -f bib -k BidragA2016)"
contains "utan eget: journalsubtitle ärvs" "journalsubtitle = {Undertitel för numret}" "$out"
out="$(prun --lang sv -k Annat2016)"
lacks "article->book oförändrad: ingen journaltitle" "Tidskrift" "$out"
out="$(prun -f bib -k Annat2016)"
lacks "article->book: ingen journaltitle" "journaltitle" "$out"
contains "article->book: ärver som förut (publisher)" "publisher = {Waxmann}" "$out"

# --- @legislation: Lunds APA 7-guide, "SFS ÅÅÅÅ:Nummer. *Titel*. URL"
cat > "$TMP/lag.bib" <<'BIB'
@legislation{Skollag, number = {2010:800}, title = {Skollag}, version = {2026:1636},
  institution = {Utbildningsdepartementet}, year = {2010}, location = {Stockholm},
  url = {https://www.riksdagen.se/sv/dokument-och-lagar/dokument/svensk-forfattningssamling/skollag-2010800_sfs-2010-800/}}
@legislation{HF, number = {SFS 1993:100}, title = {Högskoleförordning (1993:100)}}
@legislation{Annat, number = {2011:144}, series = {SKOLFS}, title = {Föreskrift}}
@law{Alias, number = {1998:808}, title = {Miljöbalk}, note = {Anmärkning}}
@legislation{AnnatNr, number = {1998:808}, title = {Lag (1999:1)}}
@legislation{Mitt, number = {2018:1197}, title = {Lag (2018:1197) om Förenta nationernas konvention om barnets rättigheter}}
@legislation{MittAnnat, number = {2018:1197}, title = {Lag (1999:1) om något}}
@legislation{UtanNr, author = {{Riksdagen}}, title = {Utan nummer}}
@legislation{SerieVersion, number = {2011:144}, series = {SKOLFS}, title = {Föreskrift},
  version = {2020:5}, note = {Anm}}
BIB
lrun() { "$PY" "$BIBBER" -b "$TMP/lag.bib" "$@" 2>/dev/null; }
check "lag sv: beteckning, kursiv titel, lydelse, url" \
    "SFS 2010:800. *Skollag* [ändrad t.o.m. SFS 2026:1636]. https://www.riksdagen.se/sv/dokument-och-lagar/dokument/svensk-forfattningssamling/skollag-2010800_sfs-2010-800/" \
    "$(lrun --lang sv -k Skollag)"
contains "lag en: lydelse" "*Skollag* [amended up to and including SFS 2026:1636]." "$(lrun --lang en -k Skollag)"
out="$(lrun --lang sv -k Skollag)"
lacks "lag: inget årtal i parentes" "(2010)" "$out"
lacks "lag: inget departement" "Utbildningsdepartementet" "$out"
check "lag: SFS-prefix i numret, titelns nummer stryks" "SFS 1993:100. *Högskoleförordning*." "$(lrun --lang sv -k HF)"
check "lag: annan författningssamling via series" "SKOLFS 2011:144. *Föreskrift*." "$(lrun --lang sv -k Annat)"
check "lag: @law som alias, utan note" "SFS 1998:808. *Miljöbalk*." "$(lrun --lang sv -k Alias)"
check "lag: annat nummer i titeln står kvar" "SFS 1998:808. *Lag (1999:1)*." "$(lrun --lang sv -k AnnatNr)"
check "lag: numret stryks mitt i titeln (UU2026apa7offentligt)" \
    "SFS 2018:1197. *Lag om Förenta nationernas konvention om barnets rättigheter*." "$(lrun --lang sv -k Mitt)"
check "lag: annat nummer mitt i titeln står kvar" "SFS 2018:1197. *Lag (1999:1) om något*." "$(lrun --lang sv -k MittAnnat)"
check "lag: utan nummer står författaren som beteckning" "Riksdagen. *Utan nummer*." "$(lrun --lang sv -k UtanNr)"
check "lag: version tar series-prefixet, utan note" \
    "SKOLFS 2011:144. *Föreskrift* [ändrad t.o.m. SKOLFS 2020:5]." "$(lrun --lang sv -k SerieVersion)"
# Arbetsnoter får aldrig hamna i en referenslista: alla posttyper × fält × stilar
{ for t in article book collection incollection inbook inproceedings periodical phdthesis thesis \
           report techreport misc online manual unpublished legislation dataset software; do
      echo "@$t{N$t, author = {Ek, Bo}, title = {Titel}, journaltitle = {T}, booktitle = {B}, number = {2010:1}, year = {2020}, url = {https://example.org/}, note = {HEMLIG}, annotate = {HEMLIG}, annote = {HEMLIG}, annotation = {HEMLIG}, addendum = {HEMLIG}, comment = {HEMLIG}}"
  done; } > "$TMP/noter.bib"
out="$(for s in apa chicago; do for l in sv en; do grep -o 'N[a-z]*,' "$TMP/noter.bib" | tr -d , | while read -r k; do
    "$PY" "$BIBBER" -b "$TMP/noter.bib" --style $s --lang $l -k "$k" 2>/dev/null; done; done; done)"
contains "noter: posterna skrivs ut" "Titel" "$out"
lacks "noter: skrivs aldrig ut, någon typ eller stil" "HEMLIG" "$out"
check "lag: kort form" "SFS 1993:100. Högskoleförordning" \
    "$("$PY" -c 'import sys; sys.path.insert(0, sys.argv[1]); import bibber; print(bibber.build_standard_reference_short({"entrytype": "legislation", "number": "1993:100", "title": "Högskoleförordning (1993:100)"}))' "$(dirname "$BIBBER")" 2>&1)"

# --- titleaddon: APA-beskrivning i hakparentes efter titeln (Purdue OWL, Review)
cat > "$TMP/addon.bib" <<'BIB'
@periodical{Nummer, title = {Religion \& Livsfrågor}, year = {2026}, volume = {58}, number = {3}, titleaddon = {Temanummer}}
@article{Recension, author = {Björlin, Olle}, title = {Smältdegel och mångkultur?}, crossref = {Nummer}, pages = {14},
  titleaddon = {Recension av Simon Sorgenfrei, »Öppna era hjärtan«, Norstedts 2026}}
@article{Utrop, author = {Ek, Anna}, title = {Äntligen!}, journal = {Tidskrift}, volume = {1}, titleaddon = {[Ledare]}}
@book{BokUppl, author = {Basu, Sanjay}, title = {History and civics}, edition = {2}, publisher = {Frank}, year = {2016}, titleaddon = {Class 6}}
@phdthesis{AvhOvers, author = {Ek, Anna}, title = {Titel}, school = {Uppsala universitet}, year = {2020}, titleaddon = {Translated title}}
@incollection{KapAddon, author = {Ek, Anna}, title = {Kapitel}, booktitle = {Bok}, editor = {Ek, Bo}, pages = {1-2}, year = {2020}, titleaddon = {Förord}}
BIB
arun() { "$PY" "$BIBBER" -b "$TMP/addon.bib" "$@" 2>/dev/null; }
check "titleaddon: recension, frågetecken står kvar, punkt efter hakparentes" \
    "Björlin, O. (2026). Smältdegel och mångkultur? [Recension av Simon Sorgenfrei, »Öppna era hjärtan«, Norstedts 2026]. *Religion & Livsfrågor*, *58*(3), 14." \
    "$(arun --lang sv -k Recension)"
lacks "titleaddon: numrets titleaddon följer inte med" "Temanummer" "$(arun --lang sv -k Recension)"
check "titleaddon: utropstecken, klamrar i fältet dubbleras inte" "Ek, A. (u.å.). Äntligen! [Ledare]. *Tidskrift*, *1*." "$(arun --lang sv -k Utrop)"
check "titleaddon: bok, efter upplagan" "Basu, S. (2016). *History and civics* (2 uppl.) [Class 6]. Frank." "$(arun --lang sv -k BokUppl)"
check "titleaddon: avhandling, före avhandlingsetiketten" "Ek, A. (2020). *Titel* [Translated title] [Doktorsavhandling, Uppsala universitet]." "$(arun --lang sv -k AvhOvers)"
contains "titleaddon: kapitel" "Kapitel [Förord]. I B. Ek (Red.), *Bok*" "$(arun --lang sv -k KapAddon)"

# --- Rapporter: *Titel* (Typ nummer). Utgivare. (Lunds APA 7-guide, Rapporter)
cat > "$TMP/rapport.bib" <<'BIB'
@report{TypNr, author = {{Skolinspektionen}}, title = {Vetenskaplig grund}, type = {Tematisk kvalitetsgranskning},
  number = {400-2017:10221}, institution = {Skolinspektionen}, year = {2019}, url = {https://example.org/r}}
@report{SerieNr, author = {Selander, Sven-Åke}, title = {Livstolkning}, series = {Rapporter om utbildning}, number = {3},
  institution = {Lunds universitet}, year = {1994}}
@techreport{Nyckel, author = {Ek, Anna}, title = {Mätning}, type = {resreport}, number = {12}, institution = {KAU}, year = {2020}}
@techreport{BaraNr, author = {{Högskolan Dalarna}}, title = {Anvisningar}, number = {dnr C 2023/1464}, year = {2023}}
@report{BaraTyp, author = {Ek, Anna}, title = {Granskning}, type = {intern rapport}, institution = {Karlstads universitet}, year = {2016}}
@report{BaraSerie, author = {Ek, Anna}, title = {Kartläggning}, series = {Vetenskapsrådets rapporter}, publisher = {Vetenskapsrådet}, year = {2015}}
@report{SerieTyp, author = {Ek, Anna}, title = {Utvärdering}, type = {Teknisk rapport}, series = {Serien}, number = {5}, year = {2020}}
@report{Sidor, author = {Ek, Anna}, title = {Fallstudie}, institution = {Högskolan Väst}, pages = {152}, year = {2019}}
@report{Beteckning, author = {{SOU 2019:64}}, title = {Nya regler för skolor med konfessionell inriktning}, year = {2019}}
BIB
rrun() { "$PY" "$BIBBER" -b "$TMP/rapport.bib" "$@" 2>/dev/null; }
check "rapport: typ och nummer, utgivare = författare" \
    "Skolinspektionen. (2019). *Vetenskaplig grund* (Tematisk kvalitetsgranskning 400-2017:10221). https://example.org/r" \
    "$(rrun --lang sv -k TypNr)"
check "rapport en: No. före numret" \
    "Skolinspektionen. (2019). *Vetenskaplig grund* (Tematisk kvalitetsgranskning No. 400-2017:10221). https://example.org/r" \
    "$(rrun --lang en -k TypNr)"
check "rapport: serie och nummer, institution som utgivare" \
    "Selander, S.-Å. (1994). *Livstolkning* (Rapporter om utbildning 3). Lunds universitet." "$(rrun --lang sv -k SerieNr)"
check "rapport: biblatex-typnyckel översätts (sv)" "Ek, A. (2020). *Mätning* (Forskningsrapport 12). KAU." "$(rrun --lang sv -k Nyckel)"
check "rapport: biblatex-typnyckel översätts (en)" "Ek, A. (2020). *Mätning* (Research report No. 12). KAU." "$(rrun --lang en -k Nyckel)"
check "rapport: nummer utan typ står ensamt" "Högskolan Dalarna. (2023). *Anvisningar* (dnr C 2023/1464)." "$(rrun --lang sv -k BaraNr)"
check "rapport: typ utan nummer är en beskrivning" \
    "Ek, A. (2016). *Granskning* [Intern rapport]. Karlstads universitet." "$(rrun --lang sv -k BaraTyp)"
check "rapport: serie utan nummer i parentes" \
    "Ek, A. (2015). *Kartläggning* (Vetenskapsrådets rapporter). Vetenskapsrådet." "$(rrun --lang sv -k BaraSerie)"
check "rapport: serie och typ, numret hör till serien" "Ek, A. (2020). *Utvärdering* (Serien 5) [Teknisk rapport]." "$(rrun --lang sv -k SerieTyp)"
check "rapport: sidantal står kvar" "Ek, A. (2019). *Fallstudie*. Högskolan Väst. s. 152." "$(rrun --lang sv -k Sidor)"
check "rapport: offentligt tryck med beteckning som författare" \
    "SOU 2019:64. (2019). *Nya regler för skolor med konfessionell inriktning*." "$(rrun --lang sv -k Beteckning)"

# --- Översatta titlar (title_translation_<språk>), alias i ids, --no-translation
cat > "$TMP/tr.bib" <<'EOF'
@article{TrArt2012, author = {Ek, Anna}, title = {Essentialism i skolan}, subtitle = {ett problem}, title_translation_en = {Essentialism in school: A problem}, journaltitle = {Tidskrift}, number = {2}, pages = {1--2}, year = {2012}, ids = {TrArt2012sv, TrArt2012eng}}
@book{TrBok2010, author = {Berg, Hans}, title = {Religionsdidaktik}, subtitle = {Ein Leitfaden}, title_translation_sv = {Religionsdidaktik: En handledning}, title_translation_en = {[Religious didactics: A guide]}, edition = {2}, titleaddon = {Studienausgabe}, publisher = {Verlag}, year = {2010}}
@legislation{TrLag, number = {1988:534}, title = {Djurskyddslag (1988:534)}, title_translation_en = {Swedish Animal Welfare Act}, version = {2019:66}, year = {1988}}
@phdthesis{TrAvh2015, author = {Ek, Anna}, title = {Om skolan}, title_translation_en = {On school}, school = {Lärosäte}, year = {2015}}
@incollection{TrKap2020, author = {Ek, Anna}, title = {Kapitlet}, title_translation_en = {The chapter}, booktitle = {Boken}, editor = {Berg, Hans}, pages = {3--4}, publisher = {Förlag}, year = {2020}}
@book{TrKlam2001, author = {Ek, Anna}, title = {Boken}, title_translation_en = {[The] book [revised]}, titleaddon = {[Del 1] och [Del 2]}, year = {2001}}
@report{TrRap2019, author = {Ek, Anna}, title = {Rapporten}, title_translation_en = {The report}, type = {Rapport}, number = {7}, institution = {Verket}, year = {2019}}
EOF
trun() { "$PY" "$BIBBER" -b "$TMP/tr.bib" "$@" 2>/dev/null; }
check "översättning: artikel en, efter undertiteln" \
    "Ek, A. (2012). Essentialism i skolan: Ett problem [Essentialism in school: A problem]. *Tidskrift*, (2), 1–2." "$(trun --lang en -k TrArt2012)"
check "översättning: inget sv-fält, ingen hakparentes" \
    "Ek, A. (2012). Essentialism i skolan: Ett problem. *Tidskrift*, (2), 1–2." "$(trun --lang sv -k TrArt2012)"
check "översättning: bok, före upplaga och titleaddon, utanför kursiven" \
    "Berg, H. (2010). *Religionsdidaktik: Ein Leitfaden* [Religionsdidaktik: En handledning] (2 uppl.) [Studienausgabe]. Verlag." "$(trun --lang sv -k TrBok2010)"
check "översättning: klamrar i fältet dubbleras inte" \
    "Berg, H. (2010). *Religionsdidaktik: Ein Leitfaden* [Religious didactics: A guide] (2nd ed.) [Studienausgabe]. Verlag." "$(trun --lang en -k TrBok2010)"
check "översättning: lag, före lydelsen" \
    "SFS 1988:534. *Djurskyddslag* [Swedish Animal Welfare Act] [amended up to and including SFS 2019:66]." "$(trun --lang en -k TrLag)"
check "översättning: avhandling, före avhandlingsetiketten" \
    "Ek, A. (2015). *Om skolan* [On school] [Doctoral dissertation, Lärosäte]." "$(trun --lang en -k TrAvh2015)"
check "översättning: kapitel, boktiteln översätts inte" \
    "Ek, A. (2020). Kapitlet [The chapter]. In H. Berg (Ed.), *Boken* (pp. 3–4). Förlag." "$(trun --lang en -k TrKap2020)"
check "översättning: rapport, före rapportbeteckningen" \
    "Ek, A. (2019). *Rapporten* [The report] (Rapport No. 7). Verket." "$(trun --lang en -k TrRap2019)"
check "alias i ids ger posten" "$(trun --lang en -k TrArt2012)" "$(trun --lang en -k TrArt2012eng)"
check "alias i ids, skiftlägesokänsligt" "$(trun --lang en -k TrArt2012)" "$(trun --lang en -k trart2012SV)"
check "--no-translation-for KEY: bara den nyckeln" \
    "$(printf '%s\n\n%s' "Ek, A. (2012). Essentialism i skolan: Ett problem. *Tidskrift*, (2), 1–2." "Berg, H. (2010). *Religionsdidaktik: Ein Leitfaden* [Religious didactics: A guide] (2nd ed.) [Studienausgabe]. Verlag.")" \
    "$(trun --lang en -k TrArt2012 TrBok2010 --no-translation-for TrArt2012)"
check "--no-translation: alla" \
    "SFS 1988:534. *Djurskyddslag* [amended up to and including SFS 2019:66]." "$(trun --lang en -k TrLag --no-translation)"
check "--no-translation-for med alias" \
    "Ek, A. (2012). Essentialism i skolan: Ett problem. *Tidskrift*, (2), 1–2." "$(trun --lang en -k TrArt2012 --no-translation-for TrArt2012eng)"

# Flaggan sväljer inga argument: söktermer, en positionell .bib och -k efter den.
check "--no-translation före -k" \
    "SFS 1988:534. *Djurskyddslag* [amended up to and including SFS 2019:66]." "$(trun --lang en --no-translation -k TrLag)"
out="$("$PY" "$BIBBER" --lang en -b "$TMP/tr.bib" --no-translation Essentialism -n1 2>/dev/null)"
contains "--no-translation före sökterm" "Essentialism i skolan: Ett problem. *Tidskrift*" "$out"
out="$("$PY" "$BIBBER" --lang en -n1 --no-translation "$TMP/tr.bib" Essentialism 2>/dev/null)"
contains "--no-translation före positionell .bib" "Essentialism i skolan: Ett problem. *Tidskrift*" "$out"
check "--no-translation-for upprepas" \
    "$(printf '%s\n\n%s' "Ek, A. (2012). Essentialism i skolan: Ett problem. *Tidskrift*, (2), 1–2." "SFS 1988:534. *Djurskyddslag* [amended up to and including SFS 2019:66].")" \
    "$(trun --lang en --no-translation-for TrArt2012 -k TrArt2012 TrLag --no-translation-for TrLag)"
check "klamrar: bara ett omslutande par tas bort (översättning och titleaddon)" \
    "Ek, A. (2001). *Boken* [[The] book [revised]] [[Del 1] och [Del 2]]." "$(trun --lang en -k TrKlam2001)"

# --- Version: x.y.z på release-taggen, x.y.z+commit annars (samma regel som bifrost)
V="$TMP/vrepo"; mkdir -p "$V"
cp "$BIBBER" "$V/bibber.py"
printf '[project]\nname = "bibber"\nversion = "9.8.7"\n' > "$V/pyproject.toml"
g() { git -C "$V" -c core.hooksPath=/dev/null -c user.name=t -c user.email=t@t -c commit.gpgsign=false "$@" >/dev/null 2>&1; }
vrun() { "$PY" "$V/bibber.py" "$@" 2>&1; }
check "version: utan .git, den släppta versionen" "bibber 9.8.7" "$(vrun --version)"
g init -q; g add -A; g commit -qm init
sha="$(git -C "$V" rev-parse --short=7 HEAD)"
check "version: otaggad commit ger +sha" "bibber 9.8.7+$sha" "$(vrun --version)"
check "version: -V är samma flagga" "bibber 9.8.7+$sha" "$(vrun -V)"
g tag v9.8.6
check "version: en tagg för en annan version räknas inte" "bibber 9.8.7+$sha" "$(vrun --version)"
g tag v9.8.7
check "version: på release-taggen" "bibber 9.8.7" "$(vrun --version)"
printf '\n' >> "$V/pyproject.toml"; g commit -qam efter
sha2="$(git -C "$V" rev-parse --short=7 HEAD)"
check "version: commit efter taggen ger +sha" "bibber 9.8.7+$sha2" "$(vrun --version)"
check "version: arbetskatalogens repo används inte" "bibber 9.8.7+$sha2" "$(cd "$ROOT" && vrun --version)"
W="$TMP/vwt"; g worktree add -q "$W" v9.8.7
check "version: worktree (.git är en fil) på taggen" "bibber 9.8.7" "$("$PY" "$W/bibber.py" --version 2>&1)"
mv "$V/.git" "$V/.git-off"; mkdir "$V/.git"
check "version: .git utan svar från git ger +unknown" "bibber 9.8.7+unknown" "$(vrun --version)"
rmdir "$V/.git"; mv "$V/.git-off" "$V/.git"
out="$("$PY" "$BIBBER" -v --lang en -b "$TMP/main.bib" -k Org2025 2>&1)"
contains "version: -v är fortfarande verbose" "Loading file: $TMP/main.bib" "$out"
case "$out" in *"bibber "[0-9]*) FAIL=$((FAIL + 1)); echo "FAIL version: -v skriver ut versionen" ;; *) PASS=$((PASS + 1)) ;; esac
D="$TMP/decoy"; mkdir -p "$D"; git -C "$D" -c core.hooksPath=/dev/null init -q
git -C "$D" -c core.hooksPath=/dev/null -c user.name=t -c user.email=t@t -c commit.gpgsign=false commit -q --allow-empty -m decoy
git -C "$D" tag v9.8.7
check "version: GIT_DIR till ett annat repo påverkar inte" "bibber 9.8.7+$sha2" "$(GIT_DIR="$D/.git" GIT_WORK_TREE="$D" vrun --version)"
printf '[project]\nname = "bibber"\n' > "$V/pyproject.toml"; g commit -qam utanversion
check "version: pyproject utan version tar inte miljöns" "bibber unknown+$(git -C "$V" rev-parse --short=7 HEAD)" "$(vrun --version)"

# --- Utan författare: titeln på författarplatsen (#5; PurdueOWLndapa7authors s. 4,
# LUB2026apa7nolistedauthor s. 1). Titelledet behåller sin kursiv/raka form.
cat > "$TMP/anon.bib" <<'EOF'
@book{AnonBok, title = {Merriam-Webster's collegiate dictionary}, edition = {11}, publisher = {Merriam-Webster}, year = {2003}}
@incollection{AnonKap, title = {Karyotype}, booktitle = {A dictionary of ecology}, editor = {Allaby, Michael}, edition = {5}, publisher = {Oxford University Press}, year = {2015}}
@article{AnonArt, title = {Rajkumari Amrit Kaur, 75, dies}, journaltitle = {The New York Times}, year = {1964}, url = {https://example.org/kaur}}
@online{AnonWeb, title = {Webbsidan}, url = {https://example.org/sida}, year = {2020}}
@book{AnonTr, title = {Bibel 2000}, title_translation_en = {Bible 2000}, publisher = {Verbum}, year = {2000}}
@book{AnonFraga, title = {Vad är religion?}, publisher = {Förlag}, year = {2001}}
@misc{AnonInget, year = {2000}}
@report{AnonRap, title = {Tillsyn med framsyn}, type = {Rapport}, number = {5675}, publisher = {Naturvårdsverket}, year = {2007}, url = {https://example.org/rapport}}
@report{AnonRapAddon, title = {Tillsyn}, titleaddon = {Sammanfattning}, number = {12}, publisher = {Verket}, year = {2007}}
@phdthesis{AnonAvh, title = {En avhandling}, school = {Karlstads universitet}, year = {2010}}
@inproceedings{AnonKonf, title = {A paper}, booktitle = {Proc of X}, pages = {1--5}, publisher = {ACM}, year = {2019}}
@unpublished{AnonManus, title = {Manus}, publisher = {Förlag}, year = {2019}}
EOF
arun() { "$PY" "$BIBBER" -b "$TMP/anon.bib" "$@" 2>/dev/null; }
check "utan författare: bok, kursiv titel och upplaga före året" \
    "*Merriam-Webster's collegiate dictionary* (11th ed.). (2003). Merriam-Webster." "$(arun --lang en -k AnonBok)"
check "utan författare: kapitel, rak titel, redaktören står kvar i I-ledet" \
    "Karyotype. (2015). In M. Allaby (Ed.), *A dictionary of ecology* (5th ed.). Oxford University Press." "$(arun --lang en -k AnonKap)"
check "utan författare: artikel, rak titel" \
    "Rajkumari Amrit Kaur, 75, dies. (1964). *The New York Times*. https://example.org/kaur" "$(arun --lang en -k AnonArt)"
check "utan författare: webbsida, kursiv titel" \
    "*Webbsidan*. (2020). https://example.org/sida" "$(arun --lang sv -k AnonWeb)"
check "utan författare: översättningen följer titeln en gång" \
    "*Bibel 2000* [Bible 2000]. (2000). Verbum." "$(arun --lang en -k AnonTr)"
check "utan författare: titel som slutar på ? får ingen punkt" \
    "*Vad är religion?* (2001). Förlag." "$(arun --lang sv -k AnonFraga)"
check "utan författare och titel: Unknown står kvar" \
    "Unknown. (2000). *Untitled*." "$(arun --lang en -k AnonInget)"
lacks "utan författare: inget Unknown" "Unknown" "$(arun --lang en -k AnonBok)"
# Varje gren sätter sitt eget title_end; matrisen låser var titelledet slutar.
# Rapportnumret och avhandlingens hakparentes hör till titelledet och flyttar med.
check "utan författare: rapport, numret följer titeln före året" \
    "*Tillsyn med framsyn* (Rapport No. 5675). (2007). Naturvårdsverket. https://example.org/rapport" "$(arun --lang en -k AnonRap)"
check "utan författare: rapport, nummer och beskrivning före året" \
    "*Tillsyn* (12) [Sammanfattning]. (2007). Verket." "$(arun --lang sv -k AnonRapAddon)"
check "utan författare: avhandling, hakparentesen följer titeln" \
    "*En avhandling* [Doctoral dissertation, Karlstads universitet]. (2010)." "$(arun --lang en -k AnonAvh)"
check "utan författare: konferensbidrag, rak titel och I-ledet efter året" \
    "A paper. (2019). In *Proc of X* (pp. 1–5). ACM." "$(arun --lang en -k AnonKonf)"
# Övriga typer (else-grenen): bara gränsen låses här; titelns kursiv är #22.
contains "utan författare: övrig typ, året efter titeln och före utgivaren" \
    "Manus. (2019). Förlag." "$(arun --lang en -k AnonManus | tr -d '*')"

# --- Fältnamn är skiftlägesokänsliga i BibTeX: AUTHOR = läses som author (#19)
cat > "$TMP/upper.bib" <<'EOF'
@article{Upp2024,
 AUTHOR = {Liu, Xunqian},
 TITLE = {Titeln},
 JOURNAL = {Tidskriften},
 Volume = {15},
 NUMBER = {9},
 YEAR = {2024}
}
@book{UppBok, Editor = {Roe, Rick}, Title = {Boken}, Publisher = {Förlag}, Year = {2020}}
@incollection{UppKap, Author = {Doe, Jane}, Title = {Kapitlet}, Pages = {1--10}, CROSSREF = {UppBok}}
@book{UppDubb, title = {Första}, TITLE = {Andra}, publisher = {F}, year = {2019}}
@book{UppTom, author = {}, AUTHOR = {Late, Lisa}, title = {Boken}, publisher = {F}, year = {2019}}
EOF
urun() { "$PY" "$BIBBER" -b "$TMP/upper.bib" "$@" 2>/dev/null; }
check "versala fältnamn: artikel" \
    "Liu, X. (2024). Titeln. *Tidskriften*, *15*(9)." "$(urun --lang en -k Upp2024)"
check "versala fältnamn: crossref-arv" \
    "Doe, J. (2020). Kapitlet. In R. Roe (Ed.), *Boken* (pp. 1–10). Förlag." "$(urun --lang en -k UppKap)"
check "versala fältnamn: dubblett, det första vinner" \
    "*Första*. (2019). F." "$(urun --lang en -k UppDubb)"
check "versala fältnamn: ett tomt första värde skuggar inte" \
    "Late, L. (2019). *Boken*. F." "$(urun --lang en -k UppTom)"

# --- Årssuffix: samma författare och år i ett -k-anrop ger a, b, … (#27;
# PurdueOWLndapa7authors s. 5; LUB2026apa7anotherlanguage: Ljungberg (2002a)).
# Mer specifikt datum sist, sedan titel alfabetiskt; utskriftsordningen är
# anroparens. Ensam nyckel, olika år och olika författare ger inget suffix.
cat > "$TMP/suffix.bib" <<'EOF'
@misc{TeiB, author = {{TEI Consortium}}, title = {Guidelines, chapter 22}, year = {2026}, publisher = {TEI}}
@misc{TeiA, author = {{TEI Consortium}}, title = {Guidelines, chapter 12}, year = {2026}, publisher = {TEI}}
@misc{TeiOld, author = {{TEI Consortium}}, title = {Guidelines, chapter 1}, year = {2025}, publisher = {TEI}}
@article{BerB, author = {Berndt, Thomas J.}, title = {Friendship and three A's}, journal = {J}, year = {2004}}
@article{BerA, author = {Berndt, Thomas J.}, title = {Children's friendships}, journal = {J}, year = {2004}}
@article{AnnanA, author = {Annan, Anna}, title = {Annat verk}, journal = {J}, year = {2004}}
@article{DatB, author = {Dat, Dan}, title = {Alfa}, journal = {J}, year = {2010}, date = {2010-05-02}}
@article{DatA, author = {Dat, Dan}, title = {Omega}, journal = {J}, year = {2010}, date = {2010-03-01}}
@article{DatC, author = {Dat, Dan}, title = {Zeta}, journal = {J}, year = {2010}}
@article{NdA, author = {Nd, Nina}, title = {Ett}, journal = {J}}
@article{NdB, author = {Nd, Nina}, title = {Två}, journal = {J}}
@article{EdA, editor = {Ed, Eva}, title = {Redigerad}, journal = {J}, year = {2001}}
@article{EdB, author = {Ed, Eva}, title = {Skriven}, journal = {J}, year = {2001}}
EOF
srun() { "$PY" "$BIBBER" -b "$TMP/suffix.bib" "$@" 2>/dev/null; }
check "årssuffix: organisation, bokstav efter titelordning (kapitel 12 före 22)" \
"TEI Consortium. (2026a). *Guidelines, chapter 12*. TEI.

TEI Consortium. (2026b). *Guidelines, chapter 22*. TEI." "$(srun --lang en -k TeiA TeiB)"
check "årssuffix: utskriftsordningen följer anroparen, bokstaven APA-ordningen" \
"TEI Consortium. (2026b). *Guidelines, chapter 22*. TEI.

TEI Consortium. (2026a). *Guidelines, chapter 12*. TEI." "$(srun --lang en -k TeiB TeiA)"
check "årssuffix: personförfattare" \
"Berndt, T. J. (2004b). Friendship and three A's. *J*.

Berndt, T. J. (2004a). Children's friendships. *J*." "$(srun --lang en -k BerB BerA)"
check "årssuffix: svenska" \
"Berndt, T. J. (2004b). Friendship and three A's. *J*.

Berndt, T. J. (2004a). Children's friendships. *J*." "$(srun --lang sv -k BerB BerA)"
check "årssuffix: --keys-fil" \
"Berndt, T. J. (2004a). Children's friendships. *J*.

Berndt, T. J. (2004b). Friendship and three A's. *J*." "$(printf 'BerA\nBerB\n' | srun --lang en --keys -)"
check "årssuffix: samma år, olika författare får inget" \
"Annan, A. (2004). Annat verk. *J*.

Berndt, T. J. (2004a). Children's friendships. *J*." "$(srun --lang en -k AnnanA BerA BerB | head -3)"
check "årssuffix: ensam nyckel får inget" \
"TEI Consortium. (2026). *Guidelines, chapter 22*. TEI." "$(srun --lang en -k TeiB)"
check "årssuffix: olika år får inget" \
"TEI Consortium. (2025). *Guidelines, chapter 1*. TEI." "$(srun --lang en -k TeiOld TeiA | head -1)"
check "årssuffix: samma nyckel två gånger räknas en gång" \
"TEI Consortium. (2026). *Guidelines, chapter 22*. TEI.

TEI Consortium. (2026). *Guidelines, chapter 22*. TEI." "$(srun --lang en -k TeiB TeiB)"
check "årssuffix: bara år först, sedan datum kronologiskt" \
"Dat, D. (2010c). Alfa. *J*.

Dat, D. (2010b). Omega. *J*.

Dat, D. (2010a). Zeta. *J*." "$(srun --lang en -k DatB DatA DatC)"
check "årssuffix: n.d. får inget suffix (regeln står inte i guiderna)" \
"Nd, N. (n.d.). Ett. *J*.

Nd, N. (n.d.). Två. *J*." "$(srun --lang en -k NdA NdB)"
check "årssuffix: redaktör och författare är olika grupper" \
"Ed, E. (Ed.). (2001). Redigerad. *J*.

Ed, E. (2001). Skriven. *J*." "$(srun --lang en -k EdA EdB)"
check "årssuffix: bib-utdata oförändrat" "0" "$(srun -f bib -k TeiA TeiB | grep -c '2026[ab]')"

# --- Årssuffix grupperas på författarledet som skrivs ut, inte på BibTeX-strängen
# (#27): allt i rå BibTeX som inte syns i utskriften ska ge samma grupp.
cat > "$TMP/suffixrend.bib" <<'EOF'
@article{RaA, author = {Doe, Jane}, title = {Alfa}, journal = {J}, year = {2020}}
@article{RaB, author = {Doe, {Jane}}, title = {Beta}, journal = {J}, year = {2020}}
@article{RbA, author = {Hedlund, Åsa}, title = {Alfa}, journal = {J}, year = {2020}}
@article{RbB, author = {Hedlund, {\AA}sa}, title = {Beta}, journal = {J}, year = {2020}}
@article{RcA, author = {Doe, Jane}, title = {Alfa}, journal = {J}, year = {2020}}
@article{RcB, author = {Doe, J.}, title = {Beta}, journal = {J}, year = {2020}}
@article{RdA, author = {Doe,   Jane}, title = {Alfa}, journal = {J}, year = {2020}}
@article{RdB, author = {Doe, Jane}, title = {Beta}, journal = {J}, year = {2020}}
@article{ReA, author = {Doe, Jane and Roe, Rick}, title = {Alfa}, journal = {J}, year = {2020}}
@article{ReB, author = {Doe, Jane  and  Roe, Rick}, title = {Beta}, journal = {J}, year = {2020}}
@article{RfA, author = {Doe, Jane}, title = {Alfa}, journal = {J}, year = {2020}}
@article{RfB, author = {Doe, Rick}, title = {Beta}, journal = {J}, year = {2020}}
@article{RgA, author = {Doe, Jane}, title = {Alfa}, journal = {J}, year = {2020}}
@article{RgB, author = {Doe, Jane and Roe, Rick}, title = {Beta}, journal = {J}, year = {2020}}
@article{RhA, author = {Doe, Jane}, title = {Alfa}, journal = {J}, year = {2020}}
@article{RhB, author = {Doe, Janet}, title = {Beta}, journal = {J}, year = {2020}}
@article{RjA, author = {Jane Doe}, title = {Alfa}, journal = {J}, year = {2020}}
@article{RjB, author = {Doe, Jane}, title = {Beta}, journal = {J}, year = {2020}}
@misc{RiA, author = {{Doe, Jane}}, title = {Alfa}, year = {2020}}
@misc{RiB, author = {{Doe, Jane}}, title = {Beta}, year = {2020}}
EOF
rrun() { "$PY" "$BIBBER" -b "$TMP/suffixrend.bib" --lang en "$@" 2>/dev/null; }
rgrp() { rrun -k "$1" "$2" | grep -o '([0-9]\{4\}[a-z]\{0,1\})' | tr '\n' ' '; }
check "årssuffix, renderad grupp: klammer runt förnamn" "(2020a) (2020b) " "$(rgrp RaA RaB)"
check "årssuffix, renderad grupp: LaTeX-escape mot unicode" "(2020a) (2020b) " "$(rgrp RbA RbB)"
check "årssuffix, renderad grupp: fullt förnamn mot initial" "(2020a) (2020b) " "$(rgrp RcA RcB)"
check "årssuffix, renderad grupp: extra blanksteg" "(2020a) (2020b) " "$(rgrp RdA RdB)"
check "årssuffix, renderad grupp: and-separator med blanksteg" "(2020a) (2020b) " "$(rgrp ReA ReB)"
check "årssuffix, renderad grupp: olika initial ger inget suffix" "(2020) (2020) " "$(rgrp RfA RfB)"
check "årssuffix, renderad grupp: en författare mot två ger inget suffix" "(2020) (2020) " "$(rgrp RgA RgB)"
check "årssuffix, renderad grupp: Jane mot Janet har samma initial och grupperas" "(2020a) (2020b) " "$(rgrp RhA RhB)"
check "årssuffix, renderad grupp: 'Förnamn Efternamn' och 'Efternamn, Förnamn' grupperas" "(2020a) (2020b) " "$(rgrp RjA RjB)"
check "årssuffix, renderad grupp: gruppförfattare i klammer" "(2020a) (2020b) " "$(rgrp RiA RiB)"

# --- Årssuffix: `month` i BibTeX ger samma datumnyckel som biblatex-`date`
# (Codex-fynd på PR #28): mars "Zeta" före maj "Alpha", och {3}, mar och
# 2020-03 är samma datum. Bara år räknas som mindre specifikt än år + månad.
cat > "$TMP/suffixmonth.bib" <<'EOF'
@article{CodMay, author = {Codex, Carl}, title = {Alpha}, journal = {J}, year = {2020}, month = {May}}
@article{CodMar, author = {Codex, Carl}, title = {Zeta}, journal = {J}, year = {2020}, month = mar}
@article{EqDate, author = {Eq, Eva}, title = {Alpha}, journal = {J}, year = {2020}, date = {2020-03}}
@article{EqNum, author = {Eq, Eva}, title = {Bravo}, journal = {J}, year = {2020}, month = {3}}
@article{EqMar, author = {Eq, Eva}, title = {Charlie}, journal = {J}, year = {2020}, month = mar}
@article{YfMar, author = {Yonly, Sara}, title = {Alpha}, journal = {J}, year = {2020}, month = {3}}
@article{YfYear, author = {Yonly, Sara}, title = {Zulu}, journal = {J}, year = {2020}}
@article{CaseDate, author = {Case, Clara}, title = {Alpha}, journal = {J}, year = {2020}, date = {2020-03}}
@article{CasePad, author = {Case, Clara}, title = {Bravo}, journal = {J}, year = {2020}, month = {03}}
@article{CaseFull, author = {Case, Clara}, title = {Charlie}, journal = {J}, year = {2020}, month = {MARCH}}
EOF
mrun() { "$PY" "$BIBBER" -b "$TMP/suffixmonth.bib" --lang en "$@" 2>/dev/null; }
check "årssuffix, month: Codex-exemplet maj Alpha och mars Zeta kronologiskt" \
"Codex, C. (2020b). Alpha. *J*.

Codex, C. (2020a). Zeta. *J*." "$(mrun -k CodMay CodMar)"
check "årssuffix, month: {3} och mar ger samma ordning som date 2020-03" \
"Eq, E. (2020c). Charlie. *J*.

Eq, E. (2020b). Bravo. *J*.

Eq, E. (2020a). Alpha. *J*." "$(mrun -k EqMar EqNum EqDate)"
check "årssuffix, month: bara år före år + månad" \
"Yonly, S. (2020b). Alpha. *J*.

Yonly, S. (2020a). Zulu. *J*." "$(mrun -k YfMar YfYear)"
check "årssuffix, month: {03} och MARCH ger samma ordning som date 2020-03" \
"Case, C. (2020c). Charlie. *J*.

Case, C. (2020b). Bravo. *J*.

Case, C. (2020a). Alpha. *J*." "$(mrun -k CaseFull CasePad CaseDate)"

# --- Årssuffix: inledande "A"/"An"/"The" ignoreras i titelnyckeln
# (McAdoo2022apaalphabetize); utskriften är oförändrad. Hela ordet krävs:
# "Another" behålls, och en titel som bara är "The" kraschar inte.
cat > "$TMP/suffixarticle.bib" <<'EOF'
@article{TA1, author = {Art, Anna}, title = {The apple}, journal = {J}, year = {2020}}
@article{TA2, author = {Art, Anna}, title = {Banana}, journal = {J}, year = {2020}}
@article{TB1, author = {Piece, Pia}, title = {A mango}, journal = {J}, year = {2020}}
@article{TB2, author = {Piece, Pia}, title = {an apple}, journal = {J}, year = {2020}}
@article{TB3, author = {Piece, Pia}, title = {Banana}, journal = {J}, year = {2020}}
@article{TC1, author = {Whole, Wendy}, title = {Another zebra}, journal = {J}, year = {2020}}
@article{TC2, author = {Whole, Wendy}, title = {The avocado}, journal = {J}, year = {2020}}
@article{TC3, author = {Whole, Wendy}, title = {Banana}, journal = {J}, year = {2020}}
@article{TD1, author = {Only, Olga}, title = {The}, journal = {J}, year = {2020}}
@article{TD2, author = {Only, Olga}, title = {the apple}, journal = {J}, year = {2020}}
@article{TD3, author = {Only, Olga}, title = {Banana}, journal = {J}, year = {2020}}
EOF
arun() { "$PY" "$BIBBER" -b "$TMP/suffixarticle.bib" --lang en "$@" 2>/dev/null; }
check "årssuffix, artikel: The apple före Banana (apple a, Banana b)" \
"Art, A. (2020a). The apple. *J*.

Art, A. (2020b). Banana. *J*." "$(arun -k TA1 TA2)"
check "årssuffix, artikel: A och an ignoreras (an apple a, Banana b, A mango c)" \
"Piece, P. (2020c). A mango. *J*.

Piece, P. (2020a). An apple. *J*.

Piece, P. (2020b). Banana. *J*." "$(arun -k TB1 TB2 TB3)"
check "årssuffix, artikel: Another strippas inte (helt ord)" \
"Whole, W. (2020a). Another zebra. *J*.

Whole, W. (2020b). The avocado. *J*.

Whole, W. (2020c). Banana. *J*." "$(arun -k TC1 TC2 TC3)"
check "årssuffix, artikel: titel som bara är The kraschar inte och står kvar" \
"Only, O. (2020c). The. *J*.

Only, O. (2020a). The apple. *J*.

Only, O. (2020b). Banana. *J*." "$(arun -k TD1 TD2 TD3)"

# --- Förnamn Efternamn vänds till Efternamn, F. precis som Efternamn, Förnamn
# (#29). Former × roller enligt BibTeX:s namnregler (Kime2024biblatex320,
# avsnitt 2.3.3).
cat > "$TMP/firstlast.bib" <<'EOF'
@book{FA1, author = {Jane Doe}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FA2, author = {Doe, Jane}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FA3, author = {Ludwig van Beethoven}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FA4, author = {van Beethoven, Ludwig}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FA5, author = {Doe, Jr, Jane}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FA6, author = {Jane Mary Doe}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FA7, author = {Hans-Günter Heimbrock}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FA8, author = {J. R. R. Tolkien}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FA9, author = {{\AA}sa {\"O}berg}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FA10, author = {{Världshälsoorganisationen}}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FA11, author = {Juan de la Cruz}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FA12, author = {Plato}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FA13, author = {Jane Doe, Jr}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FA14, author = {Doe, III, Jane}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FA15, author = {Doe, Sr, Jane}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FA16, author = {Doe, Jr., Jane}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FH1, author = {bell hooks}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FH2, author = {hooks, bell}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FH3, author = {Hooks, Bell}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FH4, author = {van der Waal, P. N.}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FE1, editor = {Jane Doe}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FE2, editor = {Doe, Jane}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FE3, editor = {Ludwig van Beethoven}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FE4, editor = {van Beethoven, Ludwig}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FE5, editor = {Doe, Jr, Jane}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FE6, editor = {Jane Mary Doe}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FE7, editor = {Hans-Günter Heimbrock}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FE8, editor = {J. R. R. Tolkien}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FE9, editor = {{\AA}sa {\"O}berg}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FE10, editor = {{Världshälsoorganisationen}}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FE11, editor = {Juan de la Cruz}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FE12, editor = {Plato}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FE13, editor = {Jane Doe, Jr}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FE14, editor = {Doe, III, Jane}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@incollection{FK1, author = {Ek, Anna}, editor = {Jane Doe}, title = {Kapitel}, booktitle = {Bok}, pages = {1-2}, publisher = {Förlag}, year = {2020}}
@incollection{FK3, author = {Ek, Anna}, editor = {Ludwig van Beethoven}, title = {Kapitel}, booktitle = {Bok}, pages = {1-2}, publisher = {Förlag}, year = {2020}}
@incollection{FK5, author = {Ek, Anna}, editor = {Doe, Jr, Jane}, title = {Kapitel}, booktitle = {Bok}, pages = {1-2}, publisher = {Förlag}, year = {2020}}
@incollection{FK7, author = {Ek, Anna}, editor = {Hans-Günter Heimbrock}, title = {Kapitel}, booktitle = {Bok}, pages = {1-2}, publisher = {Förlag}, year = {2020}}
@incollection{FK9, author = {Ek, Anna}, editor = {{\AA}sa {\"O}berg}, title = {Kapitel}, booktitle = {Bok}, pages = {1-2}, publisher = {Förlag}, year = {2020}}
@incollection{FK13, author = {Ek, Anna}, editor = {Jane Doe, Jr}, title = {Kapitel}, booktitle = {Bok}, pages = {1-2}, publisher = {Förlag}, year = {2020}}
@incollection{FK14, author = {Ek, Anna}, editor = {Doe, III, Jane}, title = {Kapitel}, booktitle = {Bok}, pages = {1-2}, publisher = {Förlag}, year = {2020}}
@article{SFA, author = {Jane Doe}, title = {Alfa}, journal = {J}, year = {2020}}
@article{SFB, author = {Doe, Jane}, title = {Beta}, journal = {J}, year = {2020}}
@article{SFC, author = {Janet Doe}, title = {Gamma}, journal = {J}, year = {2020}}
@book{FB1, author = {Jane Doe and Smith, John}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FG1, author = {Doe, {Jane Mary}}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FG2, author = {{Jane Mary} Doe}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FG3, author = {Doe, {Hans-Günter} Peter}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@incollection{FKG1, author = {Ek, Anna}, editor = {Doe, {Jane Mary}}, title = {Kapitel}, booktitle = {Bok}, pages = {1-2}, publisher = {Förlag}, year = {2020}}
@incollection{FKG2, author = {Ek, Anna}, editor = {{Jane Mary} Doe}, title = {Kapitel}, booktitle = {Bok}, pages = {1-2}, publisher = {Förlag}, year = {2020}}
@incollection{FKG3, author = {Ek, Anna}, editor = {Doe, {Hans-Günter} Peter}, title = {Kapitel}, booktitle = {Bok}, pages = {1-2}, publisher = {Förlag}, year = {2020}}
@article{SD1, author = {Doe, {Jane Mary}}, title = {Alfa}, journal = {J}, year = {2020}}
@article{SD2, author = {Doe, Jane}, title = {Beta}, journal = {J}, year = {2020}}
@article{SD3, author = {Doe, Jane Mary}, title = {Gamma}, journal = {J}, year = {2020}}
@book{FO1, author = {Doe, Jane and others}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FO2, author = {Doe, Jane and Roe, Rick and others}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FEO1, editor = {Doe, Jane and others}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{FEO2, editor = {Doe, Jane and Roe, Rick and others}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@article{SO1, author = {Doe, Jane and others}, title = {Alfa}, journal = {J}, year = {2020}}
@article{SO2, author = {Doe, Jane}, title = {Beta}, journal = {J}, year = {2020}}
@article{SG1, author = {Doe, Jr, Jane}, title = {Alfa}, journal = {J}, year = {2020}}
@article{SG2, author = {Doe, Jane}, title = {Beta}, journal = {J}, year = {2020}}
@article{SG3, author = {Jane Doe, Jr}, title = {Gamma}, journal = {J}, year = {2020}}
@article{SG4, author = {Doe, III, Jane}, title = {Delta}, journal = {J}, year = {2020}}
EOF
flrun() { "$PY" "$BIBBER" -b "$TMP/firstlast.bib" "$@" 2>/dev/null; }
fgrp() { flrun --lang en -k "$1" "$2" | grep -o '([0-9]\{4\}[a-z]\{0,1\})' | tr '\n' ' '; }

# Roll: författare, svenska och engelska
check "namnformer: författare: Förnamn Efternamn" "Doe, J. (2020). *Bok*. Förlag." "$(flrun --lang sv -k FA1)"
check "namnformer: författare: Efternamn, Förnamn" "Doe, J. (2020). *Bok*. Förlag." "$(flrun --lang sv -k FA2)"
check "namnformer: författare: Förnamn von Efternamn" "van Beethoven, L. (2020). *Bok*. Förlag." "$(flrun --lang sv -k FA3)"
check "namnformer: författare: von Efternamn, Förnamn" "van Beethoven, L. (2020). *Bok*. Förlag." "$(flrun --lang sv -k FA4)"
check "namnformer: författare: Efternamn, Jr, Förnamn" "Doe, J., Jr. (2020). *Bok*. Förlag." "$(flrun --lang sv -k FA5)"
check "namnformer: författare: flera förnamn" "Doe, J. M. (2020). *Bok*. Förlag." "$(flrun --lang sv -k FA6)"
check "namnformer: författare: bindestreckat förnamn" "Heimbrock, H.-G. (2020). *Bok*. Förlag." "$(flrun --lang sv -k FA7)"
check "namnformer: författare: initialer" "Tolkien, J. R. R. (2020). *Bok*. Förlag." "$(flrun --lang sv -k FA8)"
check "namnformer: författare: LaTeX-escapes" "Öberg, Å. (2020). *Bok*. Förlag." "$(flrun --lang sv -k FA9)"
check "namnformer: författare: klamrad organisation" "Världshälsoorganisationen. (2020). *Bok*. Förlag." "$(flrun --lang sv -k FA10)"
check "namnformer: författare: de la Cruz" "de la Cruz, J. (2020). *Bok*. Förlag." "$(flrun --lang sv -k FA11)"
check "namnformer: författare: ett ord" "Plato. (2020). *Bok*. Förlag." "$(flrun --lang sv -k FA12)"
check "namnformer: författare: Förnamn Efternamn (en)" "Doe, J. (2020). *Bok*. Förlag." "$(flrun --lang en -k FA1)"
check "namnformer: författare: Förnamn von Efternamn (en)" "van Beethoven, L. (2020). *Bok*. Förlag." "$(flrun --lang en -k FA3)"
check "namnformer: författare: Efternamn, Jr, Förnamn (en)" "Doe, J., Jr. (2020). *Bok*. Förlag." "$(flrun --lang en -k FA5)"
# Suffixet står efter initialerna, avskilt med komma (Alexander2026apasuffix);
# 'III' utan punkt som i verket (APA2025elementslist).
check "namnformer: författare: Förnamn Efternamn, Jr" "Doe, J., Jr. (2020). *Bok*. Förlag." "$(flrun --lang sv -k FA13)"
check "namnformer: författare: Förnamn Efternamn, Jr (en)" "Doe, J., Jr. (2020). *Bok*. Förlag." "$(flrun --lang en -k FA13)"
check "namnformer: författare: Efternamn, III, Förnamn" "Doe, J., III. (2020). *Bok*. Förlag." "$(flrun --lang sv -k FA14)"
check "namnformer: författare: Efternamn, Sr, Förnamn" "Doe, J., Sr. (2020). *Bok*. Förlag." "$(flrun --lang sv -k FA15)"
check "namnformer: författare: Efternamn, Jr., Förnamn (punkt i datan)" "Doe, J., Jr. (2020). *Bok*. Förlag." "$(flrun --lang sv -k FA16)"
# Initialen behåller datans versalisering (APA2025elementslist: författarens
# egen versalisering behålls, 'hooks, b.'); bibber kan inte skilja den från
# ett fel i datan.
check "namnformer: författare: bell hooks" "hooks, b. (2020). *Bok*. Förlag." "$(flrun --lang sv -k FH1)"
check "namnformer: författare: hooks, bell" "hooks, b. (2020). *Bok*. Förlag." "$(flrun --lang sv -k FH2)"
check "namnformer: författare: Hooks, Bell" "Hooks, B. (2020). *Bok*. Förlag." "$(flrun --lang sv -k FH3)"
check "namnformer: författare: van der Waal, P. N." "van der Waal, P. N. (2020). *Bok*. Förlag." "$(flrun --lang sv -k FH4)"

# Roll: redaktör
check "namnformer: redaktör: Förnamn Efternamn" "Doe, J. (Red.). (2020). *Bok*. Förlag." "$(flrun --lang sv -k FE1)"
check "namnformer: redaktör: Efternamn, Förnamn" "Doe, J. (Red.). (2020). *Bok*. Förlag." "$(flrun --lang sv -k FE2)"
check "namnformer: redaktör: Förnamn von Efternamn" "van Beethoven, L. (Red.). (2020). *Bok*. Förlag." "$(flrun --lang sv -k FE3)"
check "namnformer: redaktör: von Efternamn, Förnamn" "van Beethoven, L. (Red.). (2020). *Bok*. Förlag." "$(flrun --lang sv -k FE4)"
check "namnformer: redaktör: Efternamn, Jr, Förnamn" "Doe, J., Jr. (Red.). (2020). *Bok*. Förlag." "$(flrun --lang sv -k FE5)"
check "namnformer: redaktör: flera förnamn" "Doe, J. M. (Red.). (2020). *Bok*. Förlag." "$(flrun --lang sv -k FE6)"
check "namnformer: redaktör: bindestreckat förnamn" "Heimbrock, H.-G. (Red.). (2020). *Bok*. Förlag." "$(flrun --lang sv -k FE7)"
check "namnformer: redaktör: initialer" "Tolkien, J. R. R. (Red.). (2020). *Bok*. Förlag." "$(flrun --lang sv -k FE8)"
check "namnformer: redaktör: LaTeX-escapes" "Öberg, Å. (Red.). (2020). *Bok*. Förlag." "$(flrun --lang sv -k FE9)"
check "namnformer: redaktör: klamrad organisation" "Världshälsoorganisationen (Red.). (2020). *Bok*. Förlag." "$(flrun --lang sv -k FE10)"
check "namnformer: redaktör: de la Cruz" "de la Cruz, J. (Red.). (2020). *Bok*. Förlag." "$(flrun --lang sv -k FE11)"
check "namnformer: redaktör: ett ord" "Plato (Red.). (2020). *Bok*. Förlag." "$(flrun --lang sv -k FE12)"
check "namnformer: redaktör: Förnamn Efternamn, Jr" "Doe, J., Jr. (Red.). (2020). *Bok*. Förlag." "$(flrun --lang sv -k FE13)"
check "namnformer: redaktör: Efternamn, III, Förnamn" "Doe, J., III (Red.). (2020). *Bok*. Förlag." "$(flrun --lang sv -k FE14)"

# Roll: kapitelredaktör (förnamn först), svenska och engelska
check "namnformer: kapitelredaktör: Förnamn Efternamn" "Ek, A. (2020). Kapitel. I J. Doe (Red.), *Bok* (s. 1–2). Förlag." "$(flrun --lang sv -k FK1)"
check "namnformer: kapitelredaktör: Förnamn von Efternamn" "Ek, A. (2020). Kapitel. I L. van Beethoven (Red.), *Bok* (s. 1–2). Förlag." "$(flrun --lang sv -k FK3)"
check "namnformer: kapitelredaktör: Efternamn, Jr, Förnamn" "Ek, A. (2020). Kapitel. I J. Doe, Jr. (Red.), *Bok* (s. 1–2). Förlag." "$(flrun --lang sv -k FK5)"
check "namnformer: kapitelredaktör: bindestreckat förnamn" "Ek, A. (2020). Kapitel. I H.-G. Heimbrock (Red.), *Bok* (s. 1–2). Förlag." "$(flrun --lang sv -k FK7)"
check "namnformer: kapitelredaktör: LaTeX-escapes" "Ek, A. (2020). Kapitel. I Å. Öberg (Red.), *Bok* (s. 1–2). Förlag." "$(flrun --lang sv -k FK9)"
check "namnformer: kapitelredaktör: Förnamn Efternamn (en)" "Ek, A. (2020). Kapitel. In J. Doe (Ed.), *Bok* (pp. 1–2). Förlag." "$(flrun --lang en -k FK1)"
check "namnformer: kapitelredaktör: Förnamn von Efternamn (en)" "Ek, A. (2020). Kapitel. In L. van Beethoven (Ed.), *Bok* (pp. 1–2). Förlag." "$(flrun --lang en -k FK3)"
check "namnformer: kapitelredaktör: Efternamn, Jr, Förnamn (en)" "Ek, A. (2020). Kapitel. In J. Doe, Jr. (Ed.), *Bok* (pp. 1–2). Förlag." "$(flrun --lang en -k FK5)"
check "namnformer: kapitelredaktör: Förnamn Efternamn, Jr" "Ek, A. (2020). Kapitel. I J. Doe, Jr. (Red.), *Bok* (s. 1–2). Förlag." "$(flrun --lang sv -k FK13)"
check "namnformer: kapitelredaktör: Efternamn, III, Förnamn" "Ek, A. (2020). Kapitel. I J. Doe, III (Red.), *Bok* (s. 1–2). Förlag." "$(flrun --lang sv -k FK14)"

# Roll: årssuffixens gruppering behandlar båda formerna som samma författare
check "namnformer: årssuffix: Jane Doe och Doe, Jane grupperas" "(2020a) (2020b) " "$(fgrp SFA SFB)"
check "namnformer: årssuffix: Doe, Jane och Janet Doe grupperas" "(2020a) (2020b) " "$(fgrp SFB SFC)"
check "namnformer: årssuffix: Doe, Jr, Jane och Doe, Jane grupperas inte" "(2020) (2020) " "$(fgrp SG1 SG2)"
check "namnformer: årssuffix: Doe, Jr, Jane och Jane Doe, Jr grupperas" "(2020a) (2020b) " "$(fgrp SG1 SG3)"
check "namnformer: årssuffix: Doe, Jr, Jane och Doe, III, Jane grupperas inte" "(2020) (2020) " "$(fgrp SG1 SG4)"

# Blandad lista: båda formerna i samma fält
check "namnformer: blandad lista" "Doe, J., & Smith, J. (2020). *Bok*. Förlag." "$(flrun --lang sv -k FB1)"

# Klamrad förnamnsgrupp: ett element kan bära flera förnamn
check "namnformer: författare: Doe, {Jane Mary}" "Doe, J. M. (2020). *Bok*. Förlag." "$(flrun --lang sv -k FG1)"
check "namnformer: författare: {Jane Mary} Doe" "Doe, J. M. (2020). *Bok*. Förlag." "$(flrun --lang sv -k FG2)"
check "namnformer: författare: Doe, {Hans-Günter} Peter" "Doe, H.-G. P. (2020). *Bok*. Förlag." "$(flrun --lang sv -k FG3)"
check "namnformer: kapitelredaktör: Doe, {Jane Mary}" "Ek, A. (2020). Kapitel. I J. M. Doe (Red.), *Bok* (s. 1–2). Förlag." "$(flrun --lang sv -k FKG1)"
check "namnformer: kapitelredaktör: {Jane Mary} Doe" "Ek, A. (2020). Kapitel. I J. M. Doe (Red.), *Bok* (s. 1–2). Förlag." "$(flrun --lang sv -k FKG2)"
check "namnformer: kapitelredaktör: Doe, {Hans-Günter} Peter" "Ek, A. (2020). Kapitel. I H.-G. P. Doe (Red.), *Bok* (s. 1–2). Förlag." "$(flrun --lang sv -k FKG3)"
check "namnformer: årssuffix: Doe, {Jane Mary} och Doe, Jane grupperas inte" "(2020) (2020) " "$(fgrp SD1 SD2)"
check "namnformer: årssuffix: Doe, {Jane Mary} och Doe, Jane Mary grupperas" "(2020a) (2020b) " "$(fgrp SD1 SD3)"

# 'and others' trunkerar listan: et al. i stället för en person, utan &
check "namnformer: författare: ensam person + others (sv)" "Doe, J. et al. (2020). *Bok*. Förlag." "$(flrun --lang sv -k FO1)"
check "namnformer: författare: ensam person + others (en)" "Doe, J. et al. (2020). *Bok*. Förlag." "$(flrun --lang en -k FO1)"
check "namnformer: författare: två personer + others (sv)" "Doe, J., Roe, R. et al. (2020). *Bok*. Förlag." "$(flrun --lang sv -k FO2)"
check "namnformer: författare: två personer + others (en)" "Doe, J., Roe, R. et al. (2020). *Bok*. Förlag." "$(flrun --lang en -k FO2)"
check "namnformer: redaktör: ensam person + others (sv)" "Doe, J. et al. (Red.). (2020). *Bok*. Förlag." "$(flrun --lang sv -k FEO1)"
check "namnformer: redaktör: ensam person + others (en)" "Doe, J. et al. (Eds.). (2020). *Bok*. Förlag." "$(flrun --lang en -k FEO1)"
check "namnformer: redaktör: två personer + others (sv)" "Doe, J., Roe, R. et al. (Red.). (2020). *Bok*. Förlag." "$(flrun --lang sv -k FEO2)"
check "namnformer: redaktör: två personer + others (en)" "Doe, J., Roe, R. et al. (Eds.). (2020). *Bok*. Förlag." "$(flrun --lang en -k FEO2)"
check "namnformer: årssuffix: Doe, Jane and others grupperas inte med Doe, Jane" "(2020) (2020) " "$(fgrp SO1 SO2)"

# --- Suffix utanför BibTeX-positionen (#34). När suffixet skrivs sist läser
# BibTeX det som förnamn eller efternamn (Kime2024biblatex320, avsnitt
# 2.3.3); den slutna listan (Jr, Sr, II, III, IV) flyttas tillbaka till
# suffixdelen. Det är en tolkning av felskriven data, inte en BibTeX-regel.
# Formen är APA:s (Alexander2026apasuffix).
cat > "$TMP/suffixpos.bib" <<'EOF'
@book{SP1, author = {Harrell, Frank E, Jr.}, title = {Alfa}, publisher = {Förlag}, year = {2020}}
@book{SP2, author = {Bennett, Frank G., Jr.}, title = {Beta}, publisher = {Förlag}, year = {2020}}
@book{SP3, author = {Edwards, D. Brent Jr.}, title = {Gamma}, publisher = {Förlag}, year = {2020}}
@book{SP4, author = {Clanton, Dan W. Jr.}, title = {Delta}, publisher = {Förlag}, year = {2020}}
@book{SP5, author = {Woods Jr., Robert H.}, title = {Epsilon}, publisher = {Förlag}, year = {2020}}
@book{SP6, author = {Durham, Jr., W. Cole}, title = {Zeta}, publisher = {Förlag}, year = {2020}}
@book{SP7, author = {Witte, Jr, John}, title = {Eta}, publisher = {Förlag}, year = {2020}}
@book{SE1, editor = {Harrell, Frank E, Jr.}, title = {Alfa}, publisher = {Förlag}, year = {2020}}
@book{SE2, editor = {Bennett, Frank G., Jr.}, title = {Beta}, publisher = {Förlag}, year = {2020}}
@book{SE3, editor = {Edwards, D. Brent Jr.}, title = {Gamma}, publisher = {Förlag}, year = {2020}}
@book{SE4, editor = {Clanton, Dan W. Jr.}, title = {Delta}, publisher = {Förlag}, year = {2020}}
@book{SE5, editor = {Woods Jr., Robert H.}, title = {Epsilon}, publisher = {Förlag}, year = {2020}}
@book{SE6, editor = {Durham, Jr., W. Cole}, title = {Zeta}, publisher = {Förlag}, year = {2020}}
@book{SE7, editor = {Witte, Jr, John}, title = {Eta}, publisher = {Förlag}, year = {2020}}
@article{SX1, author = {Harrell, Frank E, Jr.}, title = {Alfa}, journal = {J}, year = {2020}}
@article{SX2, author = {Harrell, Jr, Frank E}, title = {Beta}, journal = {J}, year = {2020}}
@article{SX3, author = {Woods Jr., Robert H.}, title = {Gamma}, journal = {J}, year = {2020}}
@article{SX4, author = {Woods, Robert H.}, title = {Delta}, journal = {J}, year = {2020}}
@article{SX5, author = {Bennett, Frank G., Jr.}, title = {Epsilon}, journal = {J}, year = {2020}}
@article{SX6, author = {Bennett, Jr, Frank G.}, title = {Zeta}, journal = {J}, year = {2020}}
@book{SN1, author = {Prabhupāda, Swami, A. C. Bhaktivedanta}, title = {Alfa}, publisher = {Förlag}, year = {2020}}
@book{SN2, author = {Govinda, R., Singh, Abhimanyu}, title = {Beta}, publisher = {Förlag}, year = {2020}}
@book{SN3, author = {Doe, Jane, PhD}, title = {Gamma}, publisher = {Förlag}, year = {2020}}
@book{SN4, author = {Doe, Jane, IX}, title = {Delta}, publisher = {Förlag}, year = {2020}}
@book{SN5, author = {Doe, Jane, Jr., MD}, title = {Epsilon}, publisher = {Förlag}, year = {2020}}
@book{SN6, author = {Li, Ii}, title = {Zeta}, publisher = {Förlag}, year = {2020}}
@book{SN7, author = {Ii, Kim}, title = {Eta}, publisher = {Förlag}, year = {2020}}
@book{SN8, author = {Doe, Jr}, title = {Theta}, publisher = {Förlag}, year = {2020}}
@book{SN9, author = {Doe, Jane, II}, title = {Iota}, publisher = {Förlag}, year = {2020}}
@book{SN10, author = {Henry IV}, title = {Kappa}, publisher = {Förlag}, year = {2020}}
@book{SN11, author = {Doe, Ana Ii}, title = {Lambda}, publisher = {Förlag}, year = {2020}}
@book{SN12, author = {Iv Ana}, title = {My}, publisher = {Förlag}, year = {2020}}
EOF
sprun() { "$PY" "$BIBBER" -b "$TMP/suffixpos.bib" "$@" 2>/dev/null; }
spgrp() { sprun --lang en -k "$1" "$2" | grep -o '([0-9]\{4\}[a-z]\{0,1\})' | tr '\n' ' '; }

# Roll: författare
check "suffixposition: Efternamn, Förnamn, Jr. (tredje kommadel)" "Harrell, F. E., Jr. (2020). *Alfa*. Förlag." "$(sprun --lang sv -k SP1)"
check "suffixposition: Efternamn, Förnamn., Jr." "Bennett, F. G., Jr. (2020). *Beta*. Förlag." "$(sprun --lang sv -k SP2)"
check "suffixposition: suffix sist i förnamnsdelen" "Edwards, D. B., Jr. (2020). *Gamma*. Förlag." "$(sprun --lang sv -k SP3)"
check "suffixposition: suffix sist i förnamnsdelen (flera förnamn)" "Clanton, D. W., Jr. (2020). *Delta*. Förlag." "$(sprun --lang sv -k SP4)"
check "suffixposition: suffix sist i efternamnsdelen" "Woods, R. H., Jr. (2020). *Epsilon*. Förlag." "$(sprun --lang sv -k SP5)"
check "suffixposition: BibTeX-formen Durham, Jr., Förnamn" "Durham, W. C., Jr. (2020). *Zeta*. Förlag." "$(sprun --lang sv -k SP6)"
check "suffixposition: BibTeX-formen Witte, Jr, Förnamn" "Witte, J., Jr. (2020). *Eta*. Förlag." "$(sprun --lang sv -k SP7)"

# Roll: redaktör
check "suffixposition: redaktör: tredje kommadel" "Harrell, F. E., Jr. (Red.). (2020). *Alfa*. Förlag." "$(sprun --lang sv -k SE1)"
check "suffixposition: redaktör: Efternamn, Förnamn., Jr." "Bennett, F. G., Jr. (Red.). (2020). *Beta*. Förlag." "$(sprun --lang sv -k SE2)"
check "suffixposition: redaktör: suffix sist i förnamnsdelen" "Edwards, D. B., Jr. (Red.). (2020). *Gamma*. Förlag." "$(sprun --lang sv -k SE3)"
check "suffixposition: redaktör: suffix sist i förnamnsdelen (flera förnamn)" "Clanton, D. W., Jr. (Red.). (2020). *Delta*. Förlag." "$(sprun --lang sv -k SE4)"
check "suffixposition: redaktör: suffix sist i efternamnsdelen" "Woods, R. H., Jr. (Red.). (2020). *Epsilon*. Förlag." "$(sprun --lang sv -k SE5)"
check "suffixposition: redaktör: BibTeX-formen Durham, Jr., Förnamn" "Durham, W. C., Jr. (Red.). (2020). *Zeta*. Förlag." "$(sprun --lang sv -k SE6)"
check "suffixposition: redaktör: BibTeX-formen Witte, Jr, Förnamn" "Witte, J., Jr. (Red.). (2020). *Eta*. Förlag." "$(sprun --lang sv -k SE7)"

# Årssuffixets gruppering: samma författarled efter räddningen grupperas
check "suffixposition: årssuffix: tredje kommadel och BibTeX-formen grupperas" "(2020a) (2020b) " "$(spgrp SX1 SX2)"
check "suffixposition: årssuffix: Woods Jr. och Woods grupperas inte" "(2020) (2020) " "$(spgrp SX3 SX4)"
check "suffixposition: årssuffix: Bennett, Frank G., Jr. och Bennett, Jr, Frank G. grupperas" "(2020a) (2020b) " "$(spgrp SX5 SX6)"

# Kortformen följer samma positionsräddning
out="$("$PY" - "$BIBBER" <<'PY'
import importlib.machinery, importlib.util, sys
loader = importlib.machinery.SourceFileLoader("bibber", sys.argv[1])
spec = importlib.util.spec_from_loader("bibber", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
for name in ["Harrell, Frank E, Jr.", "Bennett, Frank G., Jr.", "Edwards, D. Brent Jr.",
             "Clanton, Dan W. Jr.", "Woods Jr., Robert H.", "Durham, Jr., W. Cole", "Witte, Jr, John"]:
    print(m.parse_authors_for_compact({"author": name}))
PY
)"
check "suffixposition: kortformen" "$(printf '%s\n' "Harrell F, Jr." "Bennett F, Jr." "Edwards D, Jr." "Clanton D, Jr." "Woods R, Jr." "Durham W, Jr." "Witte J, Jr.")" "$out"

# Bara den slutna listans kanoniska former är suffix (skiftlägeskänsligt), och
# ett ord som är ensamt i sin del flyttas aldrig: okända jr-delar skrivs som de
# står, som på basen 9550264.
check "suffixposition: okänd jr-del lämnas som skriven (Prabhupāda)" "Prabhupāda, Swami, A. C. Bhaktivedanta. (2020). *Alfa*. Förlag." "$(sprun --lang sv -k SN1)"
check "suffixposition: okänd jr-del lämnas som skriven (Govinda)" "Govinda, R., Singh, Abhimanyu. (2020). *Beta*. Förlag." "$(sprun --lang sv -k SN2)"
check "suffixposition: okänd jr-del lämnas som skriven (PhD)" "Doe, Jane, PhD. (2020). *Gamma*. Förlag." "$(sprun --lang sv -k SN3)"
check "suffixposition: okänd jr-del lämnas som skriven (IX)" "Doe, Jane, IX. (2020). *Delta*. Förlag." "$(sprun --lang sv -k SN4)"
check "suffixposition: okänd jr-del lämnas som skriven (MD)" "Doe, Jane, Jr., MD. (2020). *Epsilon*. Förlag." "$(sprun --lang sv -k SN5)"
check "suffixposition: Ii är ett namn, inte romerska II (Li, Ii)" "Li, I. (2020). *Zeta*. Förlag." "$(sprun --lang sv -k SN6)"
check "suffixposition: Ii som efternamn lämnas (Ii, Kim)" "Ii, K. (2020). *Eta*. Förlag." "$(sprun --lang sv -k SN7)"
check "suffixposition: Doe, Jr är Efternamn, Förnamn enligt BibTeX" "Doe, J. (2020). *Theta*. Förlag." "$(sprun --lang sv -k SN8)"
check "suffixposition: sista kommadel II flyttas" "Doe, J., II. (2020). *Iota*. Förlag." "$(sprun --lang sv -k SN9)"
check "suffixposition: Henry IV tolkas som BibTeX" "IV, H. (2020). *Kappa*. Förlag." "$(sprun --lang sv -k SN10)"
check "suffixposition: Doe, Ana Ii (Ii inte suffix)" "Doe, A. I. (2020). *Lambda*. Förlag." "$(sprun --lang sv -k SN11)"
check "suffixposition: Iv Ana" "Ana, I. (2020). *My*. Förlag." "$(sprun --lang sv -k SN12)"

# Kortformen för okända jr-delar och ensamma delar
out="$("$PY" - "$BIBBER" <<'PY'
import importlib.machinery, importlib.util, sys
loader = importlib.machinery.SourceFileLoader("bibber", sys.argv[1])
spec = importlib.util.spec_from_loader("bibber", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
for name in ["Prabhupāda, Swami, A. C. Bhaktivedanta", "Govinda, R., Singh, Abhimanyu",
             "Doe, Jane, PhD", "Doe, Jane, IX", "Doe, Jane, Jr., MD", "Li, Ii",
             "Ii, Kim", "Doe, Jr", "Doe, Jane, II", "Henry IV", "Doe, Ana Ii", "Iv Ana"]:
    print(m.parse_authors_for_compact({"author": name}))
PY
)"
check "suffixposition: kortformen för okända och ensamma delar" "$(printf '%s\n' "Prabhupāda, Swami, A. C. Bhaktivedanta" "Govinda, R., Singh, Abhimanyu" "Doe, Jane, PhD" "Doe, Jane, IX" "Doe, Jane, Jr., MD" "Li I" "Ii K" "Doe J" "Doe J, II" "IV H" "Doe A" "Ana I")" "$out"

# --- Lint (#33): varningar för misstänkta namn, exitkod 1 vid fynd.
# Reglerna ändrar inget; R3 är en informationsrad och räknas inte i exitkoden.
cat > "$TMP/lint.bib" <<'EOF'
@book{L1, author = {Advance HE}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L2, author = {He, Ming Fang}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L3, author = {van der Waal, P. N.}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L4, author = {Cook, Di}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L5, author = {{Advance HE}}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L6, author = {Coburn C. E.}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L7, author = {Brömssen, Kerstin von}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L8, author = {Govinda, R., Singh, Abhimanyu}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L9, author = {Harrell, Frank E, Jr.}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L10, author = {xu, Shi-}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L11, author = {vanAntwrpen, Jonathan}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L12, author = {Prabhupāda, Swami, A. C. Bhaktivedanta}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L13, author = {Doe, John I}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L14, author = {Durham, Jr., W. Cole}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L15, author = {Doe, Jean-Luc}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L16, author = {d'Epremesnil, Diane}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L17, author = {Press, William H.}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L18, author = {William H. Press}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L19, author = {Service, Robert}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L20, author = {Board, Charles}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L21, author = {Center, David}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L22, author = {College, Peter}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L23, author = {Group, Anna}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L24, author = {Office, Jane}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L25, author = {School, Mary}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L26, author = {Network, Bob}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L27, author = {Smith, HE}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L28, author = {Li, HE}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L29, author = {Smith HE}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L30, author = {King, V, John}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L31, author = {Smith, jr., John}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L32, author = {Smith, 3rd, John}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L33, author = {Smith, John, Jones}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L34, author = {Robert Service}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L35, author = {William Press}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L36, author = {John Board}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L37, author = {Mary College}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L38, author = {Anna School}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L39, author = {Oxford University Press}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L40, author = {School of Education}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L41, author = {Press Council}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L42, author = {Aalto University}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L43, author = {Högskolan Dalarna}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{L44, author = {Research Development and Consultancy Division (RDCD)}, title = {Bok}, publisher = {Förlag}, year = {2020}}
EOF
lrun() { "$PY" "$BIBBER" -b "$TMP/lint.bib" --lint "$@" 2>/dev/null; }
out="$(lrun --lang sv)"
expected="$(printf '%s\n' \
  "L1 [author] \"Advance HE\" R1: möjligt organisationsnamn; klamra namnet (förslag: {Advance HE})" \
  "L6 [author] \"Coburn C. E.\" R2: efternamnet är en ensam initial och namnet saknar komma" \
  "L7 [author] \"Brömssen, Kerstin von\" R5: partikel sist i förnamnsdelen (förslag: von Brömssen, Kerstin)" \
  "L8 [author] \"Govinda, R., Singh, Abhimanyu\" R6: fler komman än ett namn har; saknas 'and'?" \
  "L9 [author] \"Harrell, Frank E, Jr.\" R3: suffix räddat från fel position (informationsrad) (förslag: Harrell, Jr., Frank E)" \
  "L10 [author] \"xu, Shi-\" R7: förnamnet slutar med bindestreck" \
  "L11 [author] \"vanAntwrpen, Jonathan\" R8: hopskriven partikel eller felversaliserat efternamn" \
  "L12 [author] \"Prabhupāda, Swami, A. C. Bhaktivedanta\" R6: fler komman än ett namn har; saknas 'and'?" \
  "L29 [author] \"Smith HE\" R1: möjligt organisationsnamn; klamra namnet (förslag: {Smith HE})" \
  "L33 [author] \"Smith, John, Jones\" R6: fler komman än ett namn har; saknas 'and'?" \
  "L39 [author] \"Oxford University Press\" R1: möjligt organisationsnamn; klamra namnet (förslag: {Oxford University Press})" \
  "L40 [author] \"School of Education\" R1: möjligt organisationsnamn; klamra namnet (förslag: {School of Education})" \
  "L41 [author] \"Press Council\" R1: möjligt organisationsnamn; klamra namnet (förslag: {Press Council})" \
  "L42 [author] \"Aalto University\" R1: möjligt organisationsnamn; klamra namnet (förslag: {Aalto University})" \
  "L43 [author] \"Högskolan Dalarna\" R1: möjligt organisationsnamn; klamra namnet (förslag: {Högskolan Dalarna})" \
  "L44 [author] \"Consultancy Division (RDCD)\" R1: möjligt organisationsnamn; klamra namnet (förslag: {Consultancy Division (RDCD)})")"
check "lint: en rad per fynd" "$expected" "$out"
contains "lint: R1 sann träff" 'L1 [author] "Advance HE" R1:' "$out"
contains "lint: R2 sann träff" 'L6 [author] "Coburn C. E." R2:' "$out"
contains "lint: R3 sann träff" 'L9 [author] "Harrell, Frank E, Jr." R3:' "$out"
contains "lint: R5 sann träff" 'L7 [author] "Brömssen, Kerstin von" R5:' "$out"
contains "lint: R6 sann träff" 'L8 [author] "Govinda, R., Singh, Abhimanyu" R6:' "$out"
contains "lint: R7 sann träff" 'L10 [author] "xu, Shi-" R7:' "$out"
contains "lint: R8 sann träff" 'L11 [author] "vanAntwrpen, Jonathan" R8:' "$out"
lacks "lint: He, Ming Fang flaggas inte" "L2 [" "$out"
lacks "lint: van der Waal flaggas inte" "L3 [" "$out"
lacks "lint: Cook, Di flaggas inte" "L4 [" "$out"
lacks "lint: klamrat gruppnamn flaggas inte" "L5 [" "$out"
lacks "lint: Doe, John I flaggas inte" "L13 [" "$out"
lacks "lint: Durham, Jr., W. Cole flaggas inte" "L14 [" "$out"
lacks "lint: Doe, Jean-Luc flaggas inte" "L15 [" "$out"
lacks "lint: d'Epremesnil flaggas inte" "L16 [" "$out"
lacks "lint: Press, William H. flaggas inte" "L17 [" "$out"
lacks "lint: William H. Press flaggas inte" "L18 [" "$out"
lacks "lint: Service, Robert flaggas inte" "L19 [" "$out"
lacks "lint: Board, Charles flaggas inte" "L20 [" "$out"
lacks "lint: Center, David flaggas inte" "L21 [" "$out"
lacks "lint: College, Peter flaggas inte" "L22 [" "$out"
lacks "lint: Group, Anna flaggas inte" "L23 [" "$out"
lacks "lint: Office, Jane flaggas inte" "L24 [" "$out"
lacks "lint: School, Mary flaggas inte" "L25 [" "$out"
lacks "lint: Network, Bob flaggas inte" "L26 [" "$out"
lacks "lint: Smith, HE flaggas inte" "L27 [" "$out"
lacks "lint: Li, HE flaggas inte" "L28 [" "$out"
lacks "lint: Robert Service flaggas inte" "L34 [" "$out"
lacks "lint: William Press flaggas inte" "L35 [" "$out"
lacks "lint: John Board flaggas inte" "L36 [" "$out"
lacks "lint: Mary College flaggas inte" "L37 [" "$out"
lacks "lint: Anna School flaggas inte" "L38 [" "$out"
lacks "lint: ingen referensutskrift i lintläget" "(2020)." "$out"
"$PY" "$BIBBER" -b "$TMP/lint.bib" --lint >/dev/null 2>&1
check "lint: exitkod 1 vid fynd" "1" "$?"
cat > "$TMP/lint_info.bib" <<'EOF'
@book{I1, author = {Harrell, Frank E, Jr.}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{I2, author = {King, Martin Luther, Jr.}, title = {Bok}, publisher = {Förlag}, year = {2020}}
@book{I3, author = {Press, William H., Jr.}, title = {Bok}, publisher = {Förlag}, year = {2020}}
EOF
"$PY" "$BIBBER" -b "$TMP/lint_info.bib" --lint >"$TMP/o" 2>/dev/null
check "lint: R3 räknas inte i exitkoden" "0" "$?"
out_info="$(cat "$TMP/o")"
lacks "lint: R6 flaggar inte Harrell, Frank E, Jr." 'I1 [author] "Harrell, Frank E, Jr." R6:' "$out_info"
lacks "lint: R6 flaggar inte King, Martin Luther, Jr." 'I2 [author] "King, Martin Luther, Jr." R6:' "$out_info"
lacks "lint: R6 flaggar inte Press, William H., Jr." 'I3 [author] "Press, William H., Jr." R6:' "$out_info"
contains "lint: R3 flaggar King, Martin Luther, Jr." 'I2 [author] "King, Martin Luther, Jr." R3:' "$out_info"
"$PY" "$BIBBER" -b "$TMP/saknas.bib" --lint >/dev/null 2>&1
check "lint: exitkod 2 när filen saknas" "2" "$?"
: > "$TMP/tom.bib"
"$PY" "$BIBBER" -b "$TMP/tom.bib" --lint >/dev/null 2>&1
check "lint: exitkod 2 för tom fil" "2" "$?"
cat > "$TMP/lint_one.bib" <<'EOF'
@book{L1, author = {Advance HE}, title = {Bok}, publisher = {Förlag}, year = {2020}}
EOF
check "lint: engelska" "L1 [author] \"Advance HE\" R1: possible organization name; brace the name (suggestion: {Advance HE})" "$("$PY" "$BIBBER" -b "$TMP/lint_one.bib" --lint --lang en 2>/dev/null)"

# --- Lintens förslag är rå BibTeX-data: satt i stället för namnet ska en ny
# lintkörning vara tom, LaTeX-sekvenserna stå kvar ordagrant och namnet tolkas
# till samma person.
out="$("$PY" - "$BIBBER" <<'PY'
import importlib.machinery, importlib.util, sys
loader = importlib.machinery.SourceFileLoader("bibber", sys.argv[1])
spec = importlib.util.spec_from_loader("bibber", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
# (namn, regel, sekvens som måste stå kvar ordagrant i förslaget)
cases = [
    (r"Harrell, Frank E, Jr.", "R3", None),
    (r"Bennett, Frank G., Jr.", "R3", None),
    (r"Edwards, D. Brent Jr.", "R3", None),
    (r"Woods Jr., Robert H.", "R3", None),
    (r"Clanton, Dan W. Jr.", "R3", None),
    (r"M{\"u}ller, Hans, Jr.", "R3", r"M{\"u}ller"),
    (r"Waal, Pi{\'e}ter van der", "R5", r"Pi{\'e}ter"),
    (r"Cruz, Juan de la", "R5", None),
    (r"Eck, Nees Jan van", "R5", None),
    (r"Research \& Development Council", "R1", r"Research \& Development Council"),
    (r"Advance HE", "R1", None),
    (r"{Advance HE}", None, None),
    (r"vanAntwrpen, Jonathan", "R8", None),
    (r"Robert Service", "R1", None),
    (r"William Press", "R1", None),
    (r"John Board", "R1", None),
    (r"Mary College", "R1", None),
    (r"Anna School", "R1", None),
    (r"Oxford University Press", "R1", None),
    (r"School of Education", "R1", None),
    (r"Press Council", "R1", None),
]
for name, rule, keep in cases:
    findings = m._name_findings(name)
    sug = next((s for r, _, s in findings if r == rule), None) if rule else None
    if not sug:
        print(f"{name} | inget förslag | fynd={[r for r, _, _ in findings]}")
        continue
    kept = "-" if keep is None else str(keep in sug)
    if rule == "R1":
        print(f"{name} | {sug} | literal={m._is_literal_name(sug)} | behåller={kept} | ren={not m._name_findings(sug)}")
        continue
    parts, jr = m._parse_name(sug)
    family = " ".join(m.safe_latex_to_text(p) for p in parts.von + parts.last)
    given = " ".join(m.safe_latex_to_text(p) for p in parts.first)
    print(f"{name} | {sug} | behåller={kept} | {(family, given, m._format_suffix(jr))} | ren={not m._name_findings(sug)}")
PY
)"
expected="$(cat <<'EOF'
Harrell, Frank E, Jr. | Harrell, Jr., Frank E | behåller=- | ('Harrell', 'Frank E', 'Jr.') | ren=True
Bennett, Frank G., Jr. | Bennett, Jr., Frank G. | behåller=- | ('Bennett', 'Frank G.', 'Jr.') | ren=True
Edwards, D. Brent Jr. | Edwards, Jr., D. Brent | behåller=- | ('Edwards', 'D. Brent', 'Jr.') | ren=True
Woods Jr., Robert H. | Woods, Jr., Robert H. | behåller=- | ('Woods', 'Robert H.', 'Jr.') | ren=True
Clanton, Dan W. Jr. | Clanton, Jr., Dan W. | behåller=- | ('Clanton', 'Dan W.', 'Jr.') | ren=True
M{\"u}ller, Hans, Jr. | M{\"u}ller, Jr., Hans | behåller=True | ('Müller', 'Hans', 'Jr.') | ren=True
Waal, Pi{\'e}ter van der | van der Waal, Pi{\'e}ter | behåller=True | ('van der Waal', 'Piéter', '') | ren=True
Cruz, Juan de la | de la Cruz, Juan | behåller=- | ('de la Cruz', 'Juan', '') | ren=True
Eck, Nees Jan van | van Eck, Nees Jan | behåller=- | ('van Eck', 'Nees Jan', '') | ren=True
Research \& Development Council | {Research \& Development Council} | literal=True | behåller=True | ren=True
Advance HE | {Advance HE} | literal=True | behåller=- | ren=True
{Advance HE} | inget förslag | fynd=[]
vanAntwrpen, Jonathan | inget förslag | fynd=['R8']
Robert Service | inget förslag | fynd=[]
William Press | inget förslag | fynd=[]
John Board | inget förslag | fynd=[]
Mary College | inget förslag | fynd=[]
Anna School | inget förslag | fynd=[]
Oxford University Press | {Oxford University Press} | literal=True | behåller=- | ren=True
School of Education | {School of Education} | literal=True | behåller=- | ren=True
Press Council | {Press Council} | literal=True | behåller=- | ren=True
EOF
)"
check "lint: förslagen är råa, giltiga och lintrena" "$expected" "$out"

# --- Flersökning (#38): -q upprepas och | skiljer sökningar; listan är APA-sorterad
flera_expected="$(printf '%s\n\n%s' \
    "Huvud, A. (2000). *Från huvudfilen*. Förlag." \
    "Jahnke, F. (2021). *Toleransens altare* [Doktorsavhandling, Södertörn University].")"
out="$(run --lang sv -q "Från huvudfilen" -q "Toleransens altare")"
check "flersökning: två referenser i APA-ordning" "$flera_expected" "$out"
check "flersökning: | ger samma som -q" "$flera_expected" \
    "$(run --lang sv "Från huvudfilen | Toleransens altare")"
check "flersökning: given ordning spelar ingen roll" "$flera_expected" \
    "$(run --lang sv -q "Toleransens altare" -q "Från huvudfilen")"
check "flersökning: dublett skrivs en gång" \
    "Jahnke, F. (2021). *Toleransens altare* [Doktorsavhandling, Södertörn University]." \
    "$(run --lang sv -q "Toleransens altare" -q "Jahnke 2021")"
"$PY" "$BIBBER" -b "$TMP/main.bib" --lang sv -q A -q B -1 >/dev/null 2>"$TMP/e"; rc=$?
check "flersökning: -1 med flera sökningar är ett fel" "2" "$rc"
contains "flersökning: felmeddelandet" "kan inte användas i listläge" "$(cat "$TMP/e")"
"$PY" "$BIBBER" -b "$TMP/main.bib" --lang sv -q A -k Org2025 >/dev/null 2>"$TMP/e"; rc=$?
check "flersökning: -q med -k är ett fel" "2" "$rc"
contains "flersökning: -q/-k-meddelandet" "Flera sökningar (-q eller |) kan inte kombineras med -k." "$(cat "$TMP/e")"

# --- Varje felkombination gäller för båda sökformsätten: -q och positionell |
felkombination() { # namn, förväntat meddelande, flaggor...
    local name="$1" msg="$2"; shift 2
    local sokning rc
    for sokning in "-q A -q B" "A | B"; do
        # sökningen står först: -k med nargs="+" sväljer annars resten
        # shellcheck disable=SC2086
        "$PY" "$BIBBER" -b "$TMP/main.bib" --lang sv $sokning "$@" \
            </dev/null >/dev/null 2>"$TMP/e"; rc=$?
        check "matris $name [$sokning]: exit 2" "2" "$rc"
        contains "matris $name [$sokning]: meddelande" "$msg" "$(cat "$TMP/e")"
    done
}
felkombination "-1" "kan inte användas i listläge" -1
felkombination "-n" "kan inte användas i listläge" -n 2
felkombination "-k" "Flera sökningar (-q eller |) kan inte kombineras med -k." -k Org2025
felkombination "--key-only med -k" "--key-only kan inte kombineras med -k." \
    --key-only -k Org2025
felkombination "--key-only med -f bib" "--key-only kan inte kombineras med -f bib." \
    --key-only -f bib
felkombination "-i med --no-interactive" "-i och --no-interactive kan inte kombineras." \
    -i --no-interactive
felkombination "-i utan terminal" "-i kräver en terminal." -i
# H4: två celler till i matrisen
"$PY" "$BIBBER" -b "$TMP/main.bib" --lang sv -q A -i </dev/null >/dev/null 2>"$TMP/e"; rc=$?
check "interaktion: -i med en sökning" "2" "$rc"
"$PY" "$BIBBER" -b "$TMP/main.bib" --lang sv A -i </dev/null >/dev/null 2>"$TMP/e"; rc=$?
check "interaktion: -i med en positionell sökning" "2" "$rc"
printf 'Org2025\n' > "$TMP/nycklar.txt"
felkombination "--keys" "Flera sökningar (-q eller |) kan inte kombineras med -k." \
    --keys "$TMP/nycklar.txt"
# H2: -k (nargs="+") sväljer en efterföljande sökning; en citekey har inga blanksteg
"$PY" "$BIBBER" -b "$TMP/main.bib" --lang sv -k Org2025 "Jahnke 2021" >/dev/null 2>"$TMP/e"; rc=$?
check "-k med en sökning i värdet: exit 2" "2" "$rc"
contains "-k med en sökning i värdet: ledtråd" "ser ut som en sökning" "$(cat "$TMP/e")"
"$PY" "$BIBBER" -b "$TMP/main.bib" --lang sv -k Org2025 "A | B" >/dev/null 2>"$TMP/e"; rc=$?
check "-k med | i värdet: exit 2" "2" "$rc"

# --- Osäker sökning utan TTY: hoppas över med varning, exitkod 1
"$PY" "$BIBBER" -b "$TMP/main.bib" --lang sv -q "Skolverket 2025 Läroplan" \
    -q "Toleransens altare" </dev/null >"$TMP/o" 2>"$TMP/e"; rc=$?
check "osäker utan TTY: exitkod 1" "1" "$rc"
contains "osäker utan TTY: varningen namnger sökningen" \
    "Osäker sökning hoppades över: Skolverket 2025 Läroplan" "$(cat "$TMP/e")"
contains "osäker utan TTY: kandidaternas nycklar" "kandidater: Org2025" "$(cat "$TMP/e")"
contains "osäker utan TTY: säkra sökningar står kvar" "Toleransens altare" "$(cat "$TMP/o")"

# --- Årssuffix och år utan datum i flersökningslistan
cat > "$TMP/flera.bib" <<'EOF'
@book{SammaB, author = {Samma, Sara}, title = {Beta}, year = {2000}}
@book{SammaA, author = {Samma, Sara}, title = {Alfa}, year = {2000}}
@book{SammaU, author = {Samma, Sara}, title = {Utan}}
@book{SammaD, author = {Samma, Sara}, title = {Med}, year = {1999}}
EOF
out="$("$PY" "$BIBBER" -b "$TMP/flera.bib" --lang sv -q "Samma Beta" -q "Samma Alfa" 2>/dev/null)"
check "flersökning: årssuffix i listan" \
    "$(printf '%s\n\n%s' "Samma, S. (2000a). *Alfa*." "Samma, S. (2000b). *Beta*.")" "$out"
out="$("$PY" "$BIBBER" -b "$TMP/flera.bib" --lang sv -q "Samma Med" -q "Samma Utan" 2>/dev/null)"
check "flersökning: u.å. före daterat (PurdueOWLndapa7authors)" \
    "$(printf '%s\n\n%s' "Samma, S. (u.å.). *Utan*." "Samma, S. (1999). *Med*.")" "$out"

# --- Sorteringsnyckeln: partiklar och diakriter per --lang
out="$("$PY" - "$BIBBER" <<'PY'
import importlib.machinery, importlib.util, sys
loader = importlib.machinery.SourceFileLoader("bibber", sys.argv[1])
spec = importlib.util.spec_from_loader("bibber", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
cases = [
    ("partikel", {"entrytype": "book", "author": "von Beethoven, Ludwig"}),
    ("de", {"entrytype": "book", "author": "de la Cruz, Juan"}),
    ("å", {"entrytype": "book", "author": "Åsberg, Anna"}),
    ("ö", {"entrytype": "book", "author": "Öberg, Olle"}),
    ("z", {"entrytype": "book", "author": "Zorn, Zeb"}),
    ("ü", {"entrytype": "book", "author": "Übel, Ulla"}),
    ("vdb", {"entrytype": "book", "author": "van den Berg, Jan"}),
    ("thegrupp", {"entrytype": "book", "author": "{The Smithsonian}"}),
    ("ő", {"entrytype": "book", "author": "Őry, Ottó"}),
    ("ę", {"entrytype": "book", "author": "Ęcki, Ewa"}),
    ("ô", {"entrytype": "book", "author": "Ôberg, Ola"}),
    ("ű", {"entrytype": "book", "author": "Űbel, Ulla"}),
    ("đ", {"entrytype": "book", "author": "Đukić, Davor"}),
    ("þ", {"entrytype": "book", "author": "Þorvaldsson, Þór"}),
    ("ł", {"entrytype": "book", "author": "Łukasiewicz, Jan"}),
    ("ø", {"entrytype": "book", "author": "Øberg, Ole"}),
    ("æ", {"entrytype": "book", "author": "Æbeltoft, Bo"}),
    ("œ", {"entrytype": "book", "author": "Œuvre, Carl"}),
    ("org", {"entrytype": "book", "author": "{Skolverket}"}),
    ("grupp", {"entrytype": "book", "author": "{Skolverket, Sverige}"}),
    ("uå", {"entrytype": "book", "title": "The Alpha book"}),
    ("en", {"entrytype": "book", "author": "Doe, Jane"}),
    ("smithj", {"entrytype": "book", "author": "Smith, John"}),
    ("smitha", {"entrytype": "book", "author": "Smith, Anna"}),
    ("flera", {"entrytype": "book", "author": "Doe, Jane and Roe, Rick"}),
]
for lang in ("sv", "en"):
    m.LANGUAGE = lang
    print(lang, " ".join(
        f"{label}={str(m._author_sort_key(e)[0]).replace(chr(92) + 'x7f', '^')}"
        for label, e in cases))
PY
)"
expected="$(cat <<'EOF'
sv partikel=(('beethoven', 1, 'l.', ''),) de=(('de la cruz', 0, 'j.', ''),) å=(('^0sberg', 0, 'a.', ''),) ö=(('^4berg', 0, 'o.', ''),) z=(('zorn', 0, 'z.', ''),) ü=(('ybel', 0, 'u.', ''),) vdb=(('berg', 1, 'j.', ''),) thegrupp=(('smithsonian', 0, '', ''),) ő=(('^6ry', 0, 'o.', ''),) ę=(('^3cki', 0, 'e.', ''),) ô=(('^8berg', 0, 'o.', ''),) ű=(('ybel', 0, 'u.', ''),) đ=(('dukic', 0, 'd.', ''),) þ=(('torvaldsson', 0, 't.', ''),) ł=(('łukasiewicz', 0, 'j.', ''),) ø=(('^5berg', 0, 'o.', ''),) æ=(('^2beltoft', 0, 'b.', ''),) œ=(('^7uvre', 0, 'c.', ''),) org=(('skolverket', 0, '', ''),) grupp=(('skolverket, sverige', 0, '', ''),) uå=(('alpha book', 0, '', ''),) en=(('doe', 0, 'j.', ''),) smithj=(('smith', 0, 'j.', ''),) smitha=(('smith', 0, 'a.', ''),) flera=(('doe', 0, 'j.', ''), ('roe', 0, 'r.', ''))
en partikel=(('von beethoven', 0, 'l.', ''),) de=(('de la cruz', 0, 'j.', ''),) å=(('asberg', 0, 'a.', ''),) ö=(('oberg', 0, 'o.', ''),) z=(('zorn', 0, 'z.', ''),) ü=(('ubel', 0, 'u.', ''),) vdb=(('van den berg', 0, 'j.', ''),) thegrupp=(('smithsonian', 0, '', ''),) ő=(('ory', 0, 'o.', ''),) ę=(('ecki', 0, 'e.', ''),) ô=(('oberg', 0, 'o.', ''),) ű=(('ubel', 0, 'u.', ''),) đ=(('đukic', 0, 'd.', ''),) þ=(('þorvaldsson', 0, 'þ.', ''),) ł=(('łukasiewicz', 0, 'j.', ''),) ø=(('oberg', 0, 'o.', ''),) æ=(('aebeltoft', 0, 'b.', ''),) œ=(('oeuvre', 0, 'c.', ''),) org=(('skolverket', 0, '', ''),) grupp=(('skolverket, sverige', 0, '', ''),) uå=(('alpha book', 0, '', ''),) en=(('doe', 0, 'j.', ''),) smithj=(('smith', 0, 'j.', ''),) smitha=(('smith', 0, 'a.', ''),) flera=(('doe', 0, 'j.', ''), ('roe', 0, 'r.', ''))
EOF
)"
check "sortering: partiklar, diakriter och personer sv/en" "$expected" "$out"

# --- A1: i sv går "von X" efter lika "X", i en sorteras det under v (SOU1965_36)
cat > "$TMP/prefix.bib" <<'EOF'
@book{PrefixBrom, author = {Brömssen, Kerstin}, title = {Zqxbrom}, year = {2010}}
@book{PrefixVon, author = {von Brömssen, Kerstin}, title = {Zqxvon}, year = {2005}}
@book{PrefixEk, author = {Ek, Erik}, title = {Zqxek}, year = {2000}}
@book{PrefixBromB, author = {Brömssen, Bo}, title = {Zqxdia1}, year = {2000}}
@book{PrefixVonA, author = {von Brömssen, Anna}, title = {Zqxdia2}, year = {2000}}
EOF
prun() { "$PY" "$BIBBER" -b "$TMP/prefix.bib" "$@" 2>/dev/null; }
check "prefix: sv, von efter Brömssen" "$(printf 'PrefixBrom\nPrefixVon\nPrefixEk')" \
    "$(prun --lang sv --key-only -q zqxbrom -q zqxvon -q zqxek)"
check "prefix: sv, oberoende av sökordningen" "$(printf 'PrefixBrom\nPrefixVon\nPrefixEk')" \
    "$(prun --lang sv --key-only -q zqxek -q zqxvon -q zqxbrom)"
check "prefix: en, von under v" "$(printf 'PrefixBrom\nPrefixEk\nPrefixVon')" \
    "$(prun --lang en --key-only -q zqxbrom -q zqxvon -q zqxek)"
# D1: prefixflaggan står före initialerna -- alla Brömssen före alla von Brömssen
check "prefix: flaggan före initialerna" \
    "$(printf 'PrefixBromB\nPrefixBrom\nPrefixVonA\nPrefixVon\nPrefixEk')" \
    "$(prun --lang sv --key-only -q zqxdia1 -q zqxdia2 -q zqxbrom -q zqxvon -q zqxek)"

# --- Kompaktvyn visar nyckeln, och den överlever trunkering (#38)
out="$("$PY" - "$BIBBER" <<'PY'
import importlib.machinery, importlib.util, sys
loader = importlib.machinery.SourceFileLoader("bibber", sys.argv[1])
spec = importlib.util.spec_from_loader("bibber", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
print(m.build_compact_line(index=1, score=100.0, key="Nyckel2024",
                           authors="Efternamn, E", year="2024", title="En titel",
                           query_terms=[], max_len=95))
lång = "x" * 200
line = m.build_compact_line(index=2, score=42.5, key="Lang2020",
                            authors="Efternamn, E", year="2020", title=lång,
                            query_terms=[], max_len=60)
print(len(line), "Lang2020" in line)
PY
)"
expected="$(printf '%s\n%s' "[1] 100.0% | Nyckel2024 | Efternamn, E | 2024 | En titel" "60 True")"
check "kompaktvyn: nyckeln syns och överlever trunkering" "$expected" "$out"

# --- -i/--no-interactive: felkombinationer
"$PY" "$BIBBER" -b "$TMP/main.bib" --lang sv -q A -q B -i --no-interactive </dev/null >/dev/null 2>"$TMP/e"; rc=$?
check "interaktion: -i med --no-interactive" "2" "$rc"
contains "interaktion: -i/--no-interactive-meddelandet" \
    "-i och --no-interactive kan inte kombineras." "$(cat "$TMP/e")"
"$PY" "$BIBBER" -b "$TMP/main.bib" --lang sv --no-interactive A </dev/null >/dev/null 2>"$TMP/e"; rc=$?
check "interaktion: --no-interactive utan -q eller |" "2" "$rc"
contains "interaktion: flersökningskravet" \
    "kan bara användas med -q eller |" "$(cat "$TMP/e")"
"$PY" "$BIBBER" -b "$TMP/main.bib" --lang sv -q A -q B -i </dev/null >/dev/null 2>"$TMP/e"; rc=$?
check "interaktion: -i utan terminal" "2" "$rc"
contains "interaktion: terminalkravet" "-i kräver en terminal." "$(cat "$TMP/e")"

# --- Väljaren: val, överhopp, omläsning och EOF utan TTY (injicerad inmatning)
out="$("$PY" - "$BIBBER" <<'PY'
import contextlib, importlib.machinery, importlib.util, io, sys
loader = importlib.machinery.SourceFileLoader("bibber", sys.argv[1])
spec = importlib.util.spec_from_loader("bibber", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
cands = [{"idx": i, "key": f"K{i}", "score": 100.0 - i, "authors": "E, F",
          "year": "2020", "title": f"T{i}"} for i in range(3)]

def pick(ask):
    with contextlib.redirect_stderr(io.StringIO()):
        chosen = m.pick_candidate("sök", cands, ask=ask)
    return chosen["key"] if chosen else None

print(pick(lambda: "2"))
print(pick(lambda: "s"))
print(pick(lambda: ""))
seq = iter(["x", "9", "1"])
print(pick(lambda: next(seq)))
def eof():
    raise EOFError
print(pick(eof))
def kb():
    raise KeyboardInterrupt
try:
    pick(kb)
except KeyboardInterrupt:
    print("avbruten")
PY
)"
expected="$(printf '%s\n%s\n%s\n%s\n%s\n%s' K1 None None K0 None avbruten)"
check "väljaren: val, överhopp, omläsning, EOF och Ctrl-C" "$expected" "$out"

# --- Väljaren kopplad till flersökningen (can_ask utan TTY, injicerad ask)
out="$("$PY" - "$BIBBER" "$TMP/main.bib" <<'PY'
import contextlib, importlib.machinery, importlib.util, io, sys
loader = importlib.machinery.SourceFileLoader("bibber", sys.argv[1])
spec = importlib.util.spec_from_loader("bibber", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
m.load_bibtex([sys.argv[2]])
m.LANGUAGE = "sv"
answers = iter(["2"])
buf = io.StringIO()
with contextlib.redirect_stdout(buf), contextlib.redirect_stderr(io.StringIO()):
    rc = m.search_multiple(["Skolverket 2025 Läroplan", "Toleransens altare"],
                           can_ask=True, ask=lambda: next(answers))
print(rc, "Verbum" in buf.getvalue())
with contextlib.redirect_stdout(buf := io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
    rc = m.search_multiple(["Skolverket 2025 Läroplan"], can_ask=True, ask=lambda: "s")
print(rc, buf.getvalue() == "")
answers = iter(["1"])
with contextlib.redirect_stdout(io.StringIO()), contextlib.redirect_stderr(io.StringIO()):
    rc = m.search_multiple(["Toleransens altare"], can_ask=True, ask_all=True,
                           ask=lambda: next(answers))
print(rc)
PY
)"
expected="$(printf '%s\n%s\n%s' "0 True" "1 True" "0")"
check "väljaren: vald kandidat, överhopp och -i för säker sökning" "$expected" "$out"

# --- REPL: nyckel/key kopierar citekeyn, kopiera referensen (#39, beslut 1 och 3)
# Injicerad inmatning och ersatt copy_to_clipboard: ingen TTY, inget urklipp.
out="$("$PY" - "$BIBBER" "$TMP/main.bib" <<'PY'
import contextlib, importlib.machinery, importlib.util, io, sys
loader = importlib.machinery.SourceFileLoader("bibber", sys.argv[1])
spec = importlib.util.spec_from_loader("bibber", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
m.load_bibtex([sys.argv[2]])
keys = list(m.bib_data.keys())
m.last_shown_results = [{"idx": keys.index("Dr2021"), "key": "Dr2021"},
                        {"idx": keys.index("Bok2007"), "key": "Bok2007"}]
copied = []
m.copy_to_clipboard = copied.append
m._ensure_interactive_imports()
answers = iter(["nyckel 2", "key 1", "nyckel 9", "nyckel x", "nyckel", "avsluta"])
class FakeSession:
    def __init__(self, history=None):
        pass
    def prompt(self, text):
        return next(answers)
m.PromptSession = FakeSession
m.FileHistory = lambda *a, **k: None
m.LANGUAGE = "sv"
buf = io.StringIO()
with contextlib.redirect_stdout(buf):
    m.interactive_shell()
out_sv = buf.getvalue()
print("Nyckel kopierad: Bok2007" in out_sv)
print("Nyckel kopierad: Dr2021" in out_sv)
print("Ogiltigt index." in out_sv)
print("Ange en siffra." in out_sv)
print("Usage: key <index> / nyckel <index>" in out_sv)
print(copied)
answers = iter(["key 1", "kopiera 1", "exit"])
copied.clear()
m.LANGUAGE = "en"
buf = io.StringIO()
with contextlib.redirect_stdout(buf):
    m.interactive_shell()
out_en = buf.getvalue()
print("Key copied: Dr2021" in out_en)
print("Reference copied:" in out_en)
print(copied[0] == "Dr2021" if copied else False)
print(copied[1].startswith("Jahnke, F. (2021). *Toleransens altare*")
      if len(copied) > 1 else False)
m.LANGUAGE = "sv"
buf = io.StringIO()
with contextlib.redirect_stdout(buf):
    m._print_help()
print("nyckel <index>" in buf.getvalue() and "Kopiera citekey" in buf.getvalue())
m.LANGUAGE = "en"
buf = io.StringIO()
with contextlib.redirect_stdout(buf):
    m._print_help()
print("key <index>" in buf.getvalue() and "Copy citekey" in buf.getvalue())
PY
)"
expected="$(printf '%s\n%s\n%s\n%s\n%s\n%s\n%s\n%s\n%s\n%s\n%s\n%s' True True True True True "['Bok2007', 'Dr2021']" True True True True True True)"
check "REPL nyckel/key: citekey, etiketter och felmeddelanden" "$expected" "$out"
contains "REPL nyckel/key: --help-epilogen nämner nyckel" "nyckel <index>" \
    "$("$PY" "$BIBBER" --help)"

# --- --key-only: nycklar i stället för referenser, en per rad (#38)
check "--key-only -1" "Dr2021" "$(run --lang sv -1 --key-only "Toleransens altare")"
check "--key-only utan -1/-n ger bästa träff" "Dr2021" \
    "$(run --lang sv --key-only "Toleransens altare")"
out="$(run --lang sv -q "Från huvudfilen" -q "Toleransens altare" --key-only)"
check "--key-only i flersökning, listans ordning" "$(printf 'Delad2000\nDr2021')" "$out"
check "--key-only går tillbaka via --keys -" \
    "$(printf '%s\n\n%s' "Huvud, A. (2000). *Från huvudfilen*. Förlag." "Jahnke, F. (2021). *Toleransens altare* [Doktorsavhandling, Södertörn University].")" \
    "$(printf '%s\n' "$out" | run --lang sv --keys -)"
"$PY" "$BIBBER" -b "$TMP/main.bib" --lang sv --key-only -k Org2025 >/dev/null 2>"$TMP/e"; rc=$?
check "--key-only med -k är ett fel" "2" "$rc"
contains "--key-only/-k-meddelandet" "--key-only kan inte kombineras med -k." "$(cat "$TMP/e")"
"$PY" "$BIBBER" -b "$TMP/main.bib" --lang sv --key-only -f bib -1 x >/dev/null 2>"$TMP/e"; rc=$?
check "--key-only med -f bib är ett fel" "2" "$rc"
contains "--key-only/-f bib-meddelandet" "--key-only kan inte kombineras med -f bib." "$(cat "$TMP/e")"
# -d får inte skriva i stdout, som är datakanalen för --key-only
check "debug: -d blandar inte in sig i --key-only" "Dr2021" \
    "$(run --lang sv -d -1 --key-only "Toleransens altare")"
"$PY" "$BIBBER" -b "$TMP/main.bib" --lang sv -d -k Org2025 >"$TMP/o" 2>"$TMP/e"
contains "debug: utskriften går till stderr" "[DEBUG]" "$(cat "$TMP/e")"
lacks "debug: inget debug i stdout" "[DEBUG]" "$(cat "$TMP/o")"

# --- D3: hela listan, en cell per ordningsregel och språk
cat > "$TMP/sort.bib" <<'EOF'
@book{SortUtan, author = {Åberg, Anna}, title = {Zqxa1}}
@book{SortDatum, author = {Åberg, Anna}, title = {Zqxa2}, year = {1999}}
@book{SortEnsam, author = {Doe, Jane}, title = {Zqxa3}, year = {2000}}
@book{SortFlera, author = {Doe, Jane and Roe, Rick}, title = {Zqxa4}, year = {1999}}
@book{SortAndra, author = {Doe, Jane and Aaa, Bo}, title = {Zqxa5}, year = {2001}}
@book{SortAn, author = {Ek, Erik}, title = {An apple Zqxan}, year = {2000}}
@book{SortThe, author = {Ek, Erik}, title = {The zebra Zqxthe}, year = {2001}}
@book{SortGrupp, author = {{Skolverket}}, title = {Zqxg}, year = {2000}}
@book{SortTitel, title = {Beta utan författare Zqxbeta}, year = {2000}}
@book{SortBrom, author = {Brömssen, Kerstin}, title = {Zqxbrom}, year = {2005}}
@book{SortVon, author = {von Brömssen, Kerstin}, title = {Zqxvon}, year = {2010}}
@book{SortÅ, author = {Åsberg, Anna}, title = {Zqxå}, year = {2000}}
@book{SortÖ, author = {Öberg, Olle}, title = {Zqxö}, year = {2000}}
@book{SortZ, author = {Zorn, Zeb}, title = {Zqxz}, year = {2000}}
@book{SortSmithA, author = {Smith, Anna}, title = {Zqxsa}, year = {2020}}
@book{SortSmithJ1, author = {Smith, John}, title = {Alfa Zqxsj1}, year = {2020}}
@book{SortSmithJ2, author = {Smith, John}, title = {Beta Zqxsj2}, year = {2020}}
EOF
srun() { "$PY" "$BIBBER" -b "$TMP/sort.bib" "$@" 2>/dev/null; }
sortqueries=(-q zqxa1 -q zqxa2 -q zqxa3 -q zqxa4 -q zqxa5 -q zqxan -q zqxthe
             -q zqxg -q zqxbeta -q zqxbrom -q zqxvon -q zqxå -q zqxö -q zqxz
             -q zqxsa -q zqxsj1 -q zqxsj2)
check "sortering: hela listan, sv" \
    "$(printf '%s\n' SortTitel SortBrom SortVon SortEnsam SortAndra SortFlera \
        SortAn SortThe SortGrupp SortSmithA SortSmithJ1 SortSmithJ2 SortZ \
        SortUtan SortDatum SortÅ SortÖ)" \
    "$(srun --lang sv --key-only "${sortqueries[@]}")"
check "sortering: hela listan, en" \
    "$(printf '%s\n' SortUtan SortDatum SortÅ SortTitel SortBrom SortEnsam \
        SortAndra SortFlera SortAn SortThe SortÖ SortGrupp SortSmithA \
        SortSmithJ1 SortSmithJ2 SortVon SortZ)" \
    "$(srun --lang en --key-only "${sortqueries[@]}")"
contains "sortering: årssuffixen hänger ihop" "Smith, J. (2020a). *Alfa Zqxsj1*." \
    "$(srun --lang en -q zqxsj1 -q zqxsj2)"
contains "sortering: årssuffixen hänger ihop, b" "Smith, J. (2020b). *Beta Zqxsj2*." \
    "$(srun --lang en -q zqxsj2 -q zqxsj1)"
# --- D1: året härleds ur date när year saknas, både i poängsättning och exakthet
cat > "$TMP/dateonly.bib" <<'EOF'
@book{DateOnly, author = {Datum, Dan}, title = {Endast datum}, date = {2015-05}}
EOF
out="$("$PY" - "$BIBBER" "$TMP/dateonly.bib" <<'PY'
import importlib.machinery, importlib.util, sys
loader = importlib.machinery.SourceFileLoader("bibber", sys.argv[1])
spec = importlib.util.spec_from_loader("bibber", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
m.load_bibtex([sys.argv[2]])
m.LANGUAGE = "sv"
scored = dict(m._score_entries(["2015"]))
idx = next(i for i, e in enumerate(m.bib_data.values()) if e.get("date") == "2015-05")
print(scored[idx])
print(m._exact_terms(idx, ["2015"]))
PY
)"
check "date utan year räknas som år i poängsättningen" "$(printf '%s\n%s' 100.0 1)" "$out"
"$PY" "$BIBBER" -b "$TMP/main.bib" --lang sv --no-interactive -q "Datum 2009 Senare" \
    -q "Toleransens altare" </dev/null >"$TMP/o" 2>"$TMP/e"; rc=$?
check "date utan year är inte osäker" "0" "$rc"
contains "date utan year står kvar i listan" "Senare kapitel" "$(cat "$TMP/o")"

# --- A1: sortering och årssuffix delar författaridentitet (invariantmatris)
cat > "$TMP/matris.bib" <<'EOF'
@book{MidAaa, author = {Smith, John}, title = {Aaa}, year = {2020}}
@book{MidCcc, author = {Smith, John}, title = {Ccc}, year = {2020}}
@book{MidEnsam, author = {Smith, John}, title = {Bbb qensam}, year = {2020}}
@book{MidMed, author = {Smith, John and Doe, Anna}, title = {Bbb qmed}, year = {2020}}
@book{MidEtal, author = {Smith, John and others}, title = {Bbb qetal}, year = {2020}}
@book{MidEtal2019, author = {Smith, John and others}, title = {Nnn tidigare}, year = {2019}}
@book{MidRed, editor = {Smith, John}, title = {Bbb qred}, year = {2020}}
@book{MidJr, author = {Smith, John, Jr.}, title = {Bbb qjr}, year = {2020}}
@book{MidDia, author = {Smíth, John}, title = {Bbb qdia}, year = {2020}}
@book{MidVon, author = {von Smith, John}, title = {Bbb qvon}, year = {2020}}
@book{MidAnna, author = {Smith, Anna}, title = {Bbb qanna}, year = {2020}}
@book{MidGrupp, author = {{Skolverket}}, title = {Bbb qgrupp}, year = {2020}}
@book{MidTitel, title = {Bbb qtitel}, year = {2020}}
@book{Ar2005, author = {Smith, John}, title = {Ppp gammal}, year = {2005}}
@book{Ar2020a, author = {Smith, John}, title = {Sss xxx}, year = {2020}}
@book{Ar2020b, author = {Smith, John}, title = {Sss yyy}, year = {2020}}
@book{MidEnsam2010, author = {Smith, John}, title = {Qqq qensam}, year = {2010}}
@book{MidMed2010, author = {Smith, John and Doe, Anna}, title = {Qqq qmed}, year = {2010}}
@book{MidEtal2010, author = {Smith, John and others}, title = {Qqq qetal}, year = {2010}}
@book{MidRed2010, editor = {Smith, John}, title = {Qqq qred}, year = {2010}}
@book{MidJr2010, author = {Smith, John, Jr.}, title = {Qqq qjr}, year = {2010}}
@book{MidDia2010, author = {Smíth, John}, title = {Qqq qdia}, year = {2010}}
@book{MidVon2010, author = {von Smith, John}, title = {Qqq qvon}, year = {2010}}
@book{MidAnna2010, author = {Smith, Anna}, title = {Qqq qanna}, year = {2010}}
@book{MidGrupp2010, author = {{Skolverket}}, title = {Qqq qgrupp}, year = {2010}}
@book{MidTitel2010, title = {Qqq qtitel}, year = {2010}}
@book{TitA, author = {Tore, Tove}, title = {Ångest zqxt1}, year = {2020}}
@book{TitB, author = {Tore, Tove}, title = {Zebra zqxt2}, year = {2020}}
@book{TitC, author = {Tore, Tove}, title = {Éclair zqxt3}, year = {2020}}
@book{TitD, author = {Tore, Tove}, title = {Apple zqxt4}, year = {2020}}
@book{TitUtanA, title = {Ångest zqxt5}, year = {2020}}
@book{TitUtanB, title = {Zebra zqxt6}, year = {2020}}
@book{TitUtanC, title = {Apple zqxt7}, year = {2020}}
EOF
mrun() { "$PY" "$BIBBER" -b "$TMP/matris.bib" "$@" 2>/dev/null; }
suffix_ok() { # referensrader -> ok om suffixraderna (a, b, ...) ligger intill i ordning
    grep -v '^$' | awk 'match($0, /\(20[0-9][0-9][a-z]\)/) {
        bokstav = substr($0, RSTART + 5, 1)
        if (sist && (NR != sist + 1 || bokstav <= forra)) fel = 1
        sist = NR; forra = bokstav; n++
    }
    END { print (fel || n < 2) ? "fel" : "ok" }'
}
matris_cell_sprak() { # språk, namn, förväntade nycklar, sökningar...
    local lang="$1" form="$2" expected="$3"; shift 3
    check "matris $lang $form: listan" "$expected" \
        "$(mrun --lang "$lang" --key-only "$@")"
    check "matris $lang $form: suffixen intill i ordning" "ok" \
        "$(mrun --lang "$lang" "$@" | suffix_ok)"
}
matris_cell() { # namn, förväntade nycklar, sökningar...
    matris_cell_sprak sv "$@"
    matris_cell_sprak en "$@"
}
matris_cell ensam "$(printf 'MidAaa\nMidEnsam\nMidCcc')" -q Aaa -q "Bbb qensam" -q Ccc
matris_cell medförfattare "$(printf 'MidAaa\nMidCcc\nMidMed')" -q Aaa -q "Bbb qmed" -q Ccc
matris_cell etal "$(printf 'MidAaa\nMidCcc\nMidEtal')" -q Aaa -q "Bbb qetal" -q Ccc
matris_cell redaktör "$(printf 'MidAaa\nMidCcc\nMidRed')" -q Aaa -q "Bbb qred" -q Ccc
matris_cell jr "$(printf 'MidAaa\nMidCcc\nMidJr')" -q Aaa -q "Bbb qjr" -q Ccc
matris_cell diakrit "$(printf 'MidAaa\nMidCcc\nMidDia')" -q Aaa -q "Bbb qdia" -q Ccc
matris_cell partikel "$(printf 'MidAaa\nMidCcc\nMidVon')" -q Aaa -q "Bbb qvon" -q Ccc
matris_cell initialer "$(printf 'MidAnna\nMidAaa\nMidCcc')" -q Aaa -q "Bbb qanna" -q Ccc
matris_cell grupp "$(printf 'MidGrupp\nMidAaa\nMidCcc')" -q Aaa -q "Bbb qgrupp" -q Ccc
matris_cell titel "$(printf 'MidTitel\nMidAaa\nMidCcc')" -q Aaa -q "Bbb qtitel" -q Ccc
for lang in sv en; do
    check "matris $lang etal 2019: ensam författare först" \
        "$(printf 'MidAaa\nMidCcc\nMidEtal2019')" \
        "$(mrun --lang "$lang" --key-only -q Aaa -q "Nnn tidigare" -q Ccc)"
    check "matris $lang etal 2019: suffixen intill i ordning" "ok" \
        "$(mrun --lang "$lang" -q Aaa -q "Nnn tidigare" -q Ccc | suffix_ok)"
done
# Årsdimension: varje form prövas med verk före, mellan och efter suffixparets år.
matris_cell "år:ensam" "$(printf 'Ar2005\nMidEnsam2010\nAr2020a\nAr2020b')" \
    -q Ppp -q "Qqq qensam" -q "Sss xxx" -q "Sss yyy"
matris_cell "år:medförfattare" "$(printf 'Ar2005\nAr2020a\nAr2020b\nMidMed2010')" \
    -q Ppp -q "Qqq qmed" -q "Sss xxx" -q "Sss yyy"
matris_cell "år:etal" "$(printf 'Ar2005\nAr2020a\nAr2020b\nMidEtal2010')" \
    -q Ppp -q "Qqq qetal" -q "Sss xxx" -q "Sss yyy"
matris_cell "år:redaktör" "$(printf 'Ar2005\nMidRed2010\nAr2020a\nAr2020b')" \
    -q Ppp -q "Qqq qred" -q "Sss xxx" -q "Sss yyy"
matris_cell "år:jr" "$(printf 'Ar2005\nAr2020a\nAr2020b\nMidJr2010')" \
    -q Ppp -q "Qqq qjr" -q "Sss xxx" -q "Sss yyy"
matris_cell "år:diakrit" "$(printf 'Ar2005\nMidDia2010\nAr2020a\nAr2020b')" \
    -q Ppp -q "Qqq qdia" -q "Sss xxx" -q "Sss yyy"
matris_cell "år:partikel" "$(printf 'Ar2005\nAr2020a\nAr2020b\nMidVon2010')" \
    -q Ppp -q "Qqq qvon" -q "Sss xxx" -q "Sss yyy"
matris_cell "år:initialer" "$(printf 'MidAnna2010\nAr2005\nAr2020a\nAr2020b')" \
    -q Ppp -q "Qqq qanna" -q "Sss xxx" -q "Sss yyy"
matris_cell "år:grupp" "$(printf 'MidGrupp2010\nAr2005\nAr2020a\nAr2020b')" \
    -q Ppp -q "Qqq qgrupp" -q "Sss xxx" -q "Sss yyy"
matris_cell "år:titel" "$(printf 'MidTitel2010\nAr2005\nAr2020a\nAr2020b')" \
    -q Ppp -q "Qqq qtitel" -q "Sss xxx" -q "Sss yyy"
# Titelordningen går genom språkkollationen, också för suffixbokstäverna:
# en räknar Å som A, sv lägger Å efter Z.
matris_cell_sprak sv "titel" "$(printf 'TitD\nTitC\nTitB\nTitA')" \
    -q zqxt1 -q zqxt2 -q zqxt3 -q zqxt4
matris_cell_sprak en "titel" "$(printf 'TitA\nTitD\nTitC\nTitB')" \
    -q zqxt1 -q zqxt2 -q zqxt3 -q zqxt4
check "titel på författarplatsen, sv" "$(printf 'TitUtanC\nTitUtanB\nTitUtanA')" \
    "$(mrun --lang sv --key-only -q zqxt5 -q zqxt6 -q zqxt7)"
check "titel på författarplatsen, en" "$(printf 'TitUtanA\nTitUtanC\nTitUtanB')" \
    "$(mrun --lang en --key-only -q zqxt5 -q zqxt6 -q zqxt7)"

# --- H1: sorteringen och ledet använder samma trunkerade namnlista (21 författare)
gemensam=""
for i in $(seq -w 1 19); do gemensam="$gemensam Ee$i, A. and"; done
{
    printf '@book{BigA, author = {%s Mmm, M. and Zed, Z.}, title = {Zxaa}, year = {2020}}\n' "$gemensam"
    printf '@book{BigB, author = {%s Ooo, O. and Zed, Z.}, title = {Zxbb}, year = {2020}}\n' "$gemensam"
    printf '@book{BigC, author = {%s Nnn, N. and Yyy, Y.}, title = {Zxcc}, year = {2020}}\n' "$gemensam"
} > "$TMP/stor.bib"
mrun() { "$PY" "$BIBBER" -b "$TMP/stor.bib" "$@" 2>/dev/null; }
check "21 författare: suffixparet hålls ihop" "$(printf 'BigC\nBigA\nBigB')" \
    "$(mrun --lang en --key-only -q Zxaa -q Zxbb -q Zxcc)"
check "21 författare: suffixen intill i ordning" "ok" \
    "$(mrun --lang en -q Zxaa -q Zxbb -q Zxcc | suffix_ok)"

# --- NFC/NFD: samma ordning, suffix och träff för båda formerna (#8 punkt 1)
cat > "$TMP/norm.bib" <<'EOF'
@book{NormA, author = {Tore, Tove}, title = {Ångest zqxn1}, year = {2020}}
@book{NormB, author = {Tore, Tove}, title = {Zebra zqxn2}, year = {2020}}
@book{NormC, author = {Tore, Tove}, title = {Éclair zqxn3}, year = {2020}}
@book{NormD, author = {Åberg, Anna}, title = {Zqxn4}, year = {2020}}
@book{NormE, author = {Åberg, Anna}, title = {Zqxn5}, year = {2020}}
EOF
# NormE skrivs i NFD medan NormD är NFC: samma författare, kanoniskt ekvivalenta
"$PY" - "$TMP/norm.bib" <<'PY'
import sys, unicodedata
p = sys.argv[1]
s = open(p).read()
i = s.rindex("Åberg")
open(p, "w").write(s[:i] + unicodedata.normalize("NFD", s[i:]))
PY
"$PY" -c 'import sys, unicodedata; open(sys.argv[2], "w").write(unicodedata.normalize("NFD", open(sys.argv[1]).read()))' \
    "$TMP/norm.bib" "$TMP/norm_nfd.bib"
nrun() { local fil="$1"; shift; "$PY" "$BIBBER" -b "$fil" "$@" 2>/dev/null; }
check "NFC/NFD sv: NFC-biblioteket" "$(printf 'NormC\nNormB\nNormA')" \
    "$(nrun "$TMP/norm.bib" --lang sv --key-only -q zqxn1 -q zqxn2 -q zqxn3)"
check "NFC/NFD sv: NFD-biblioteket ger samma" "$(printf 'NormC\nNormB\nNormA')" \
    "$(nrun "$TMP/norm_nfd.bib" --lang sv --key-only -q zqxn1 -q zqxn2 -q zqxn3)"
check "NFC/NFD en: NFC-biblioteket" "$(printf 'NormA\nNormC\nNormB')" \
    "$(nrun "$TMP/norm.bib" --lang en --key-only -q zqxn1 -q zqxn2 -q zqxn3)"
check "NFC/NFD en: NFD-biblioteket ger samma" "$(printf 'NormA\nNormC\nNormB')" \
    "$(nrun "$TMP/norm_nfd.bib" --lang en --key-only -q zqxn1 -q zqxn2 -q zqxn3)"
check "NFC/NFD: samma författare i NFC och NFD får ett suffixpar" "ok" \
    "$(nrun "$TMP/norm.bib" --lang sv -q zqxn4 -q zqxn5 | suffix_ok)"
nfd_angest="$("$PY" -c 'import unicodedata; print(unicodedata.normalize("NFD", "Ångest"))')"
"$PY" "$BIBBER" -b "$TMP/norm.bib" --lang sv -q "$nfd_angest zqxn1" -q "Zebra zqxn2" \
    </dev/null >"$TMP/o" 2>"$TMP/e"; rc=$?
check "NFC/NFD: NFD-sökning mot NFC-biblioteket är säker" "0" "$rc"
contains "NFC/NFD: NFD-sökning träffar rätt" "Ångest" "$(cat "$TMP/o")"
"$PY" "$BIBBER" -b "$TMP/norm_nfd.bib" --lang sv -q "Ångest zqxn1" -q "Zebra zqxn2" \
    </dev/null >"$TMP/o" 2>"$TMP/e"; rc=$?
check "NFC/NFD: NFC-sökning mot NFD-biblioteket är säker" "0" "$rc"

# --- Mätverktyget fungerar också mot ett litet bibliotek utan acceptansexemplen
cat > "$TMP/liten.bib" <<'EOF'
@book{Liten2001, author = {Liten, Lars}, title = {En liten bok}, year = {2001}}
@book{Liten2002, author = {Liten, Lars}, title = {En annan bok}, year = {2002}}
@book{Liten2003, author = {Annan, Astrid}, title = {Tredje boken}, year = {2003}}
EOF
"$PY" "$(dirname "$BIBBER")/tools/measure_uncertainty.py" "$TMP/liten.bib" >"$TMP/o" 2>"$TMP/e"; rc=$?
check "mätverktyget: liten bib utan exemplen" "0" "$rc"
contains "mätverktyget: exemplen hoppas över" "hoppas över" "$(cat "$TMP/o")"

# --- Klassfix: antaganden om bibliotekets storlek och innehåll (#9)
# Mätverktyget: 0, 1 och 2 poster, med och utan ett av de fasta exemplen
for n in 0 1 2; do
    : > "$TMP/m$n.bib"
    [ "$n" -ge 1 ] && printf '@book{Lite1, author = {Lite, Lars}, title = {Historia ett}, year = {2001}}\n' >> "$TMP/m$n.bib"
    [ "$n" -ge 2 ] && printf '@book{Lite2, author = {Annan, Astrid}, title = {Rapport två}, year = {2002}}\n' >> "$TMP/m$n.bib"
    "$PY" "$(dirname "$BIBBER")/tools/measure_uncertainty.py" "$TMP/m$n.bib" \
        >"$TMP/o" 2>"$TMP/e"; rc=$?
    check "mätverktyget: $n poster" "0" "$rc"
    lacks "mätverktyget: $n poster kraschar inte" "Traceback" "$(cat "$TMP/e")"
done
printf '@book{Bromssen2007, author = {Brömssen, Kerstin}, title = {Reflections}, year = {2007}}\n' > "$TMP/mex.bib"
"$PY" "$(dirname "$BIBBER")/tools/measure_uncertainty.py" "$TMP/mex.bib" >"$TMP/o" 2>"$TMP/e"; rc=$?
check "mätverktyget: ett fast exempel finns" "0" "$rc"
lacks "mätverktyget: det befintliga exemplet hoppas inte över" "Bromssen2007" \
    "$(grep 'hoppas över' "$TMP/o")"
contains "mätverktyget: de saknade exemplen listas" "Jahnke2021" \
    "$(grep 'hoppas över' "$TMP/o")"

# Flersökningen i bibber: 0, 1 och 2 poster
for n in 0 1 2; do
    case "$n" in
        0) qs=(-q Zqx -q Zqy); vantat=1 ;;
        1) qs=(-q Lite -q Historia); vantat=0 ;;
        2) qs=(-q Lite -q Rapport); vantat=0 ;;
    esac
    "$PY" "$BIBBER" -b "$TMP/m$n.bib" --lang sv --no-interactive "${qs[@]}" \
        </dev/null >"$TMP/o" 2>"$TMP/e"; rc=$?
    check "flersökning: $n poster, exit" "$vantat" "$rc"
    lacks "flersökning: $n poster kraschar inte" "Traceback" "$(cat "$TMP/e")"
done
out="$("$PY" - "$BIBBER" "$TMP/m1.bib" <<'PY'
import importlib.machinery, importlib.util, sys
loader = importlib.machinery.SourceFileLoader("bibber", sys.argv[1])
spec = importlib.util.spec_from_loader("bibber", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
print(m._uncertain(["x"], []))
m.load_bibtex([sys.argv[2]])
print(m._uncertain(["lite"], [(0, 100.0)]))
PY
)"
check "_uncertain: 0 träff osäker, 1 säker träff säker" "$(printf 'True\nFalse')" "$out"

# --- D4: -q betyder alltid listläge, även med en enda sökning
out="$("$PY" "$BIBBER" -b "$TMP/main.bib" --lang sv -q "Toleransens altare" </dev/null 2>"$TMP/e")"
check "-q med en sökning: listläge, en post" \
    "Jahnke, F. (2021). *Toleransens altare* [Doktorsavhandling, Södertörn University]." "$out"
lacks "-q med en sökning: ingen -n5-reserv" "Icke-TTY" "$(cat "$TMP/e")"
"$PY" "$BIBBER" -b "$TMP/main.bib" --lang sv -q "Toleransens altare" --no-interactive \
    </dev/null >/dev/null 2>"$TMP/e"; rc=$?
check "-q med en sökning: --no-interactive tillåts" "0" "$rc"
check "-q med en sökning: --key-only" "Dr2021" \
    "$("$PY" "$BIBBER" -b "$TMP/main.bib" --lang sv -q "Toleransens altare" --key-only </dev/null 2>/dev/null)"
"$PY" "$BIBBER" -b "$TMP/main.bib" --lang sv -q "Skolverket 2025 Läroplan" \
    </dev/null >/dev/null 2>"$TMP/e"; rc=$?
check "-q med en sökning: osäker hoppas över" "1" "$rc"
"$PY" "$BIBBER" -b "$TMP/main.bib" --lang sv -q A -1 </dev/null >/dev/null 2>"$TMP/e"; rc=$?
check "-q med -1 är ett fel" "2" "$rc"

# --- H3: mätverktyget städar sin temporära katalog (egen TMPDIR, ingen kapplöpning)
mkdir -p "$TMP/tmpdir"
fore="$(ls -d "$TMP/tmpdir"/bibber-measure-* 2>/dev/null | wc -l | tr -d ' ')"
TMPDIR="$TMP/tmpdir" "$PY" "$(dirname "$BIBBER")/tools/measure_uncertainty.py" "$TMP/m1.bib" >/dev/null 2>&1
efter="$(ls -d "$TMP/tmpdir"/bibber-measure-* 2>/dev/null | wc -l | tr -d ' ')"
check "mätverktyget: temporärkatalogen städas" "$fore" "$efter"

# --- H7: listvyns filter söker också i nyckelkolumnen
out="$("$PY" - "$BIBBER" <<'PY'
import importlib.machinery, importlib.util, sys
loader = importlib.machinery.SourceFileLoader("bibber", sys.argv[1])
spec = importlib.util.spec_from_loader("bibber", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
rader = [{"key": "Nyckel2024", "authors": "A, B", "title": "Titel", "year": "2024"},
         {"key": "Annan1999", "authors": "C, D", "title": "Nyckelord i titeln", "year": "1999"}]
print(len(m._filter_results(rader, "nyckel")))
print(len(m._filter_results(rader, "c, d")))
PY
)"
check "listvyns filter: nyckelkolumnen" "$(printf '2\n1')" "$out"

# --- Listvyn i riktig körning: k nyckel, Enter referens, k i filtret är text (#39, beslut 2 och 3)
# Vyn körs med prompt_toolkits pipe-input och DummyOutput (ingen TTY);
# bara copy_to_clipboard ersätts (med en lista). Application och TextArea
# wrappas bara för att observera: appen som ska avslutas och
# dialogrutorna vars texter läses. Objekten är de riktiga.
# Ett häng i vyn ska bli en FAIL-rad, inte ett tyst stopp: tidsgräns om timeout finns.
timeout_cmd=""
command -v timeout >/dev/null 2>&1 && timeout_cmd="timeout 60"
out="$($timeout_cmd "$PY" - "$BIBBER" "$TMP/main.bib" <<'PY'
import importlib.machinery, importlib.util, sys, threading, time
loader = importlib.machinery.SourceFileLoader("bibber", sys.argv[1])
spec = importlib.util.spec_from_loader("bibber", loader)
m = importlib.util.module_from_spec(spec)
loader.exec_module(m)
m.load_bibtex([sys.argv[2]])
m.LANGUAGE = "sv"
title_of = getattr(m, "_list_view_title", lambda: "")
print("k=" in title_of() and "kopiera nyckel" in title_of())
m.LANGUAGE = "en"
print("k=" in title_of() and "copy key" in title_of())
m.LANGUAGE = "sv"
label_of = getattr(m, "_copied_label", lambda kind="reference": "")
print(label_of("key") == "Nyckel kopierad"
      and label_of("reference") == "Referens kopierad")
m.LANGUAGE = "en"
print(label_of("key") == "Key copied"
      and label_of("reference") == "Reference copied")
m.LANGUAGE = "sv"
m._ensure_interactive_imports()
from prompt_toolkit.application import create_app_session
from prompt_toolkit.input import create_pipe_input
from prompt_toolkit.output import DummyOutput
copied = []
m.copy_to_clipboard = copied.append
apps = []
RealApp = m.Application
def App(*a, **k):
    x = RealApp(*a, **k)
    apps.append(x)
    return x
m.Application = App
areas = []
RealTA = m.TextArea
def TA(*a, **k):
    x = RealTA(*a, **k)
    areas.append(x)
    return x
m.TextArea = TA
keys = list(m.bib_data.keys())
results = [{"idx": keys.index("Dr2021"), "key": "Dr2021", "score": 100.0,
            "authors": "Jahnke, F", "year": "2021",
            "title": "Toleransens altare"},
           {"idx": keys.index("Bok2007"), "key": "Bok2007", "score": 90.0,
            "authors": "Bakker, C", "year": "2007",
            "title": "Researching RE teachers"}]
def run(tokens):
    """Kör listvyn med tangenterna tokens (en sträng per tangenttryckning,
    så att pilens escape-sekvens skickas som en enhet) och ge tillbaka
    (kopierade texter, dialogruta-texter)."""
    copied.clear()
    areas.clear()
    apps.clear()
    with create_pipe_input() as inp, create_app_session(input=inp, output=DummyOutput()):
        def feed():
            time.sleep(0.5)
            for tok in tokens:
                inp.send_text(tok)
                time.sleep(0.35)
            time.sleep(0.8)
            if apps:
                apps[0].loop.call_soon_threadsafe(apps[0].exit)
        threading.Thread(target=feed, daemon=True).start()
        m.interactive_result_view_compact(results, [])
    return list(copied), [a.text for a in areas]
print(run(["k"])[0] == ["Dr2021"])
print(run(["\r"])[0] == ["Jahnke, F. (2021). *Toleransens altare* [Doktorsavhandling, Södertörn University]."])
print(run(["\x1b[B", "k"])[0] == ["Bok2007"])
c, t = run(["/", "k"])
print(c == [] and t == ["k"])
print(run(["/", "b", "o", "k", "\r", "k"])[0] == ["Bok2007"])
print(run(["/", "b", "o", "k", "\r", "\r"])[0] == ["Bakker, C., & Heimbrock, H.-G. (Red.). (2007). *Researching RE teachers: RE teachers as researchers*. Waxmann. https://doi.org/10.1000/bok"])
print(run(["/", "b", "o", "k", "\r", "\x1b[B", "k"])[0] == ["Bok2007"])
c, t = run(["/", "b", "o", "k", "\r", "\x7f", "k"])
print(c == ["Dr2021"]
      and [r["key"] for r in m.last_shown_results] == ["Dr2021", "Bok2007"])
# o öppnar den markerade träffens fil (#42); _launch ersätts, inget program startas.
opened = []
m._launch = opened.append
m.bib_data["Bok2007"]["file"] = f":{sys.argv[2]}:PDF"
c, t = run(["\x1b[B", "o"])
print(opened == [sys.argv[2]] and c == [] and t == [sys.argv[2]])
c, t = run(["o", "\r", "k"])
print(t[:1] == ["Dr2021 har ingen länkad fil."] and c == ["Dr2021"] and len(opened) == 1)
c, t = run(["/", "o"])
print(t == ["o"] and len(opened) == 1)
PY
)"
expected="$(printf 'True\n%.0s' 1 2 3 4 5 6 7 8 9 10 11 12 13 14 15)"
check "listvyn: k nyckel, Enter referens, o öppnar, pil ned, k och o i filtret text, filtrerad kopiering" "$expected" "$out"

# --- --style chicago (Chicago author-date via pandoc, bibber_csl) ---
cat > "$TMP/chicago.bib" <<'EOF'
@collection{Vol2024, editor = {Enstedt, Daniel and Flensner, Karin K.}, title = {Religious literacy in secular education: Perspectives and beyond}, series = {Religious Diversity and Education in Europe}, number = {46}, location = {Münster}, publisher = {Waxmann}, year = {2024}, langid = {english}}
@incollection{Kap2024, author = {Flensner, Karin K.}, chapter = {10}, crossref = {Vol2024}, pages = {159--176}, title = {Religious empathy}}
@incollection{Utan2024, author = {Zander, B}, crossref = {Vol2024}, title = {No pages here}}
@article{Art2020, author = {von Brömssen, Kerstin and Nixon, Graeme and Coburn, C E}, title = {Learning through religion}, journaltitle = {Journal of Beliefs \& Values}, volume = {41}, number = {2}, pages = {165-184}, doi = {https://doi.org/10.1000/x_y}, year = {2020}, langid = {english}}
@article{Cit2019, author = {Farrell, Ann}, title = {“What the hell is this?” Role negotiation}, journaltitle = {AERA Open}, volume = {5}, year = {2019}, langid = {english}}
@book{Smart1968, author = {Smart, Ninian}, title = {Secular education}, publisher = {Faber and Faber}, location = {London}, year = {1968}, langid = {english}}
@book{Sv2015, author = {Thurfjell, David}, title = {Det gudlösa folket: de postkristna svenskarna och Lagerl{\"o}f}, title_translation_en = {The godless people through time}, publisher = {Molin \& Sorgenfrei}, year = {2015}, langid = {swedish}}
@book{Nolang2015, author = {Ek, Bo}, title = {Det gudlösa folket och Lagerl{\"o}f}, publisher = {F}, year = {2015}}
@phdthesis{Dr2020, author = {Niemi, Kristian}, title = {Religion through 'mirroring'}, institution = {Stockholm University, Department of Humanities and Social Sciences Education}, publisher = {Stockholm University}, series = {Serie}, number = {7}, url = {http://urn.kb.se/resolve?urn=urn:nbn:se:su:diva-1}, year = {2020}, langid = {english}}
@phdthesis{Dr2015, author = {Kittelmann Flensner, Karin}, title = {Religious education}, institution = {Göteborgs universitet}, publisher = {Department of Literature, History of Ideas, and Religion, University of Gothenburg}, year = {2015}, langid = {english}}
@thesis{Lic2014, author = {Berg, Ann}, title = {Study visits}, type = {licentiatethesis}, institution = {Karlstad University}, year = {2014}, langid = {english}}
@book{Same2010b, author = {Alm, Eva}, title = {Zebra}, publisher = {F}, year = {2010}, langid = {english}}
@book{Same2010a, author = {Alm, Eva}, title = {Apple}, publisher = {F}, year = {2010}, langid = {english}}
@article{Tysk2025, author = {Falk, Eva}, title = {Religious education in Sweden}, journaltitle = {Zeitschrift für Pädagogik und Theologie}, year = {2025}, langid = {english}}
@article{Gemen2006, author = {Falk, Eva}, title = {Thematic analysis}, journaltitle = {Qualitative research in psychology}, year = {2006}, langid = {english}}
@collection{SvVol, editor = {Wingård, B}, title = {Livslång nyfikenhet och lärande}, publisher = {HLS}, year = {2006}, langid = {swedish}}
@incollection{EngKap, author = {Falk, Eva}, crossref = {SvVol}, title = {Participatory research}, pages = {1--9}, year = {2006}, langid = {english}}
@collection{SvUnder, editor = {Ek, Bo}, title = {Livet under ytan}, publisher = {F}, year = {2001}, langid = {swedish}}
@collection{EnUnder, editor = {Ek, Bo}, title = {Life under water}, publisher = {F}, year = {2001}, langid = {english}}
@incollection{EnSv, author = {Falk, Eva}, crossref = {SvUnder}, title = {Living under stress}, pages = {1--2}, langid = {english}}
@incollection{EnEn, author = {Falk, Eva}, crossref = {EnUnder}, title = {Living under stress}, pages = {1--2}, langid = {english}}
@incollection{SvSv, author = {Falk, Eva}, crossref = {SvUnder}, title = {Leva under press}, pages = {1--2}, langid = {swedish}}
@incollection{SvEn, author = {Falk, Eva}, crossref = {EnUnder}, title = {Leva under press}, pages = {1--2}, langid = {swedish}}
@book{Klamrad, author = {Falk, Eva}, title = {The {BEYOND} project and life {beyond {the} city} through time}, publisher = {F}, year = {2001}, langid = {english}}
@phdthesis{DrTva, author = {Falk, Eva}, title = {Two fields}, institution = {Department of History}, school = {Uppsala University}, year = {2001}, langid = {english}}
@phdthesis{DrBada, author = {Falk, Eva}, title = {Two names}, institution = {Stockholm University}, school = {Stockholms universitet}, publisher = {Department Press}, year = {2001}, langid = {english}}
@book{Citat, author = {Falk, Eva}, title = {'Through' the 'quoted' glass: a 'don't know' answer}, publisher = {F}, year = {2002}, langid = {english}}
@article{Forhand, author = {Falk, Eva}, title = {Early}, journaltitle = {J}, doi = {10.1/a\_b}, year = {2001}, langid = {english}}
@book{Apostrof, author = {Falk, Eva}, title = {The '90s and the students' voice about 50% more}, publisher = {F}, year = {2001}, langid = {english}}
@legislation{Lag, title = {Skollag}, number = {2010:800}, year = {2010}}
@periodical{Nummer, title = {Bedre Skole}, volume = {35}, year = {2023}}
EOF
chi() { "$PY" "$BIBBER" --style chicago --lang en -b "$TMP/chicago.bib" "$@" 2>"$TMP/chi.err"; }
cat > "$TMP/chicago.expected" <<'EOF'
Berg, Ann. 2014. “Study Visits.” Licentiate thesis, Karlstad University.
Brömssen, Kerstin von, Graeme Nixon, and C. E. Coburn. 2020. “Learning Through Religion.” *Journal of Beliefs & Values* 41 (2): 165–84. https://doi.org/10.1000/x_y.
Ek, Bo. 2015. *Det Gudlösa Folket Och Lagerlöf*. F.
Farrell, Ann. 2019. “‘What the Hell Is This?’ Role Negotiation.” *AERA Open* 5.
Flensner, Karin K. 2024. “Religious Empathy.” Chap. 10 in *Religious Literacy in Secular Education: Perspectives and Beyond*, edited by Daniel Enstedt and Karin K. Flensner, 159–76. Religious Diversity and Education in Europe 46. Waxmann.
Kittelmann Flensner, Karin. 2015. “Religious Education.” PhD thesis, Department of Literature, History of Ideas, and Religion, University of Gothenburg.
Niemi, Kristian. 2020. “Religion Through ‘Mirroring’.” PhD thesis, Department of Humanities and Social Sciences Education, Stockholm University. http://urn.kb.se/resolve?urn=urn:nbn:se:su:diva-1.
Smart, Ninian. 1968. *Secular Education*. Faber and Faber.
Thurfjell, David. 2015. *Det gudlösa folket: de postkristna svenskarna och Lagerlöf [The godless people through time]*. Molin & Sorgenfrei.
Zander, B. 2024. “No Pages Here.” In *Religious Literacy in Secular Education: Perspectives and Beyond*, edited by Daniel Enstedt and Karin K. Flensner. Religious Diversity and Education in Europe 46. Waxmann.
EOF
out="$(chi -k Smart1968 Sv2015 Kap2024 Utan2024 Art2020 Cit2019 Nolang2015 Dr2020 Dr2015 Lic2014)"
check "chicago: listan i stilens ordning och form" "$(cat "$TMP/chicago.expected")" "$(sed '/^$/d' <<<"$out")"
err="$(cat "$TMP/chi.err")"
contains "chicago: saknat langid sägs" "English headline capitals: Nolang2015" "$err"
contains "chicago: kapitel utan sidor sägs" "without pages in the entry: Utan2024" "$err"
out="$(chi -k "")"; rc=$?
check "tom nyckel träffar ingen post" "1:" "$rc:$out"
lacks "chicago: --no-translation" "[" "$(chi --no-translation -k Sv2015)"
check "chicago: årssuffix i listläge" "$(printf '%s\n\n%s' 'Alm, Eva. 2010a. *Apple*. F.' 'Alm, Eva. 2010b. *Zebra*. F.')" \
    "$(chi -q Zebra -q Apple --no-interactive)"
out="$(chi -n 2 Alm)"
check "chicago: -n sätts i ett anrop" $'Alm, Eva. 2010a. *Apple*. F.\nAlm, Eva. 2010b. *Zebra*. F.' "$(sort <<<"$out")"
check "chicago: -n behåller träffordningen" "$("$PY" "$BIBBER" --lang en -b "$TMP/chicago.bib" -n 2 --key-only Alm)" \
    "$(sed -E 's/.*Apple.*/Same2010a/;s/.*Zebra.*/Same2010b/' <<<"$out")"
chi -1 Ek gudlösa Lagerlöf >/dev/null
contains "chicago: -1 varnar som -k" "Nolang2015" "$(cat "$TMP/chi.err")"
check "chicago: -1" "Smart, Ninian. 1968. *Secular Education*. Faber and Faber." "$(chi -1 Smart1968)"
check "chicago: tidskriftens egna versaler behålls" "Falk, Eva. 2025. “Religious Education in Sweden.” *Zeitschrift für Pädagogik und Theologie*." "$(chi -k Tysk2025)"
check "chicago: gement tidskriftsnamn får rubrikversal" "Falk, Eva. 2006. “Thematic Analysis.” *Qualitative Research in Psychology*." "$(chi -k Gemen2006)"
check "chicago: engelskt kapitel i svensk bok" "Falk, Eva. 2006. “Participatory Research.” In *Livslång nyfikenhet och lärande*, edited by B. Wingård, 1–9. HLS." "$(chi -k EngKap)"
# Versaler: textens språk × bokens språk, och klamrat som lämnas orört.
while IFS='|' read -r k text book; do
    check "chicago: versaler $k" "Falk, Eva. 2001. “$text.” In *$book*, edited by Bo Ek, 1–2. F." "$(chi -k "$k")"
done <<'EOF'
EnSv|Living Under Stress|Livet under ytan
EnEn|Living Under Stress|Life Under Water
SvSv|Leva under press|Livet under ytan
SvEn|Leva under press|Life under water
EOF
check "chicago: klamrat behåller sin form" "Falk, Eva. 2001. *The BEYOND Project and Life beyond the city Through Time*. F." "$(chi -k Klamrad)"
check "chicago: enhet och lärosäte i var sitt fält" "Falk, Eva. 2001. “Two Fields.” PhD thesis, Department of History, Uppsala University." "$(chi -k DrTva)"
check "chicago: lärosätet en gång, inget förlag" "Falk, Eva. 2001. “Two Names.” PhD thesis, Stockholm University." "$(chi -k DrBada)"
# headline() arbetar på LaTeX-källtext: varje form in och ut.
out="$("$PY" - "$BIBBER" 2>&1 <<'PY'
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(sys.argv[1])))
import bibber_csl
for raw, want in [
    (r"a 'quoted' word", r"a ‘quoted’ word"),
    (r"'one' and 'two'", r"‘one’ and ‘two’"),
    (r"through 'mirroring'", r"{Through} ‘mirroring’"),
    (r"a 'don't know' answer", r"a ‘don't know’ answer"),
    (r"the 'caf\'e' view", r"the ‘caf\'e’ view"),
    (r"rock 'n' roll", None),
    (r"through '90s", r"{Through} '90s"),
    (r"The '90s and the students' voice", None),
    (r"WITHIN and WITHOUT", r"{WITHIN} and {WITHOUT}"),
    (r"The caf\'{e} and resum\'{e}", None),
    (r"The caf{\'e} and resum{\'e}", None),
    (r"\'Etude and \'etude", None),
    (r"``one'' and ``two''", None),
    (r"teachers' and students' views", None),
    (r"it's the child's", None),
    (r"{BEYOND} and {a {beyond} b}", None),
    (r"\& about", r"\& {About}"),
]:
    got = bibber_csl.headline(raw)
    if got != (want or raw):
        print("FEL", raw, "->", got)
print("klar")
PY
)"
check "chicago: headline() bevarar LaTeX" "klar" "$out"
check "chicago: artikel utan volym kallas inte förhandspublicerad" "Falk, Eva. 2001. “Early.” *J*. https://doi.org/10.1/a_b." "$(chi -k Forhand)"
cat > "$TMP/procent.bib" <<'EOF'
@book{Procent, author = {Falk, Eva}, title = {Varför 50% av 20\% räcker}, title_translation_en = {Why 50% is enough}, publisher = {100% Förlag}, year = {2003}, langid = {swedish}}
EOF
check "oskyddat % kapar inget fält (apa)" "Falk, E. (2003). *Varför 50% av 20% räcker* [Why 50% is enough]. 100% Förlag." "$("$PY" "$BIBBER" --lang en -b "$TMP/procent.bib" -k Procent 2>/dev/null)"
check "oskyddat % kapar inget fält (chicago)" "Falk, Eva. 2003. *Varför 50% av 20% räcker [Why 50% is enough]*. 100% Förlag." "$("$PY" "$BIBBER" --lang en --style chicago -b "$TMP/procent.bib" -k Procent 2>/dev/null)"
check "chicago: citat i titel" "Falk, Eva. 2002. *“Through” the “Quoted” Glass: A “Don’t Know” Answer*. F." "$(chi -k Citat)"
check "chicago: apostrofer och % i titel" "Falk, Eva. 2001. *The ’90s and the Students’ Voice About 50% More*. F." "$(chi -k Apostrof)"
grep -vE '^@(legislation|periodical)' "$TMP/chicago.bib" > "$TMP/chicago_ok.bib"
out="$("$PY" "$ROOT/tools/check_added_text.py" "$TMP/chicago_ok.bib" 2>&1)"; rc=$?
check "chicago: inget ord utan täckning i posten" "0:" "$rc:$out"
out="$("$PY" - "$BIBBER" "$TMP/chicago.bib" 2>/dev/null <<'PY'
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(sys.argv[1])))
import bibber as m
m.load_bibtex([sys.argv[2]])
m.STYLE, m.LANGUAGE = "chicago", "en"
copied = []
m.copy_to_clipboard = copied.append
m.last_shown_results = [{"key": "Lag"}, {"key": "Smart1968"}]
m._do_copy(0)
m._do_copy(1)
print(len(copied))
PY
)"
contains "chicago: misslyckad kopiering sägs" "could not be rendered" "$out"
check "chicago: sessionen fortsätter och bara den andra kopieras" "1" "$(tail -1 <<<"$out")"
for k in Lag Nummer; do
    out="$(chi -k Smart1968 "$k")"; rc=$?
    check "chicago: $k vägras, ingen påhittad form" "1:" "$rc:$out"
    contains "chicago: $k namnges" "no sourced form for this entry type: $k" "$(cat "$TMP/chi.err")"
done
for f in apa bib; do
    out="$(chi -f "$f" -k Smart1968)"; rc=$?
    check "chicago: -f $f krockar" "2:" "$rc:$out"
done
out="$(PATH=/nonexistent "$PY" "$BIBBER" --style chicago --lang en -b "$TMP/chicago.bib" -k Smart1968 2>"$TMP/chi.err")"; rc=$?
check "chicago: utan pandoc blir det exit 2" "2:" "$rc:$out"
contains "chicago: pandoc namnges" "requires pandoc" "$(cat "$TMP/chi.err")"
check "--style apa är förvalet" "$("$PY" "$BIBBER" --lang en -b "$TMP/chicago.bib" -k Kap2024)" \
    "$("$PY" "$BIBBER" --style apa --lang en -b "$TMP/chicago.bib" -k Kap2024)"
out="$("$PY" - "$BIBBER" "$TMP/chicago.bib" 2>/dev/null <<'PY'
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(sys.argv[1])))
import bibber as m
m.load_bibtex([sys.argv[2]])
m.STYLE = "chicago"
print(m._copy_text_for_result({"key": "Smart1968"}))
PY
)"
check "chicago: interaktiv kopiering följer stilen" "Smart, Ninian. 1968. *Secular Education*. Faber and Faber." "$out"

# --- Fristående verk (#22; PurdueOWL2026apa7books, Normandale2025apa7,
# Auckland2026apa7unpublished) och hela tidskriftsnummer (#21;
# Radboud2026apa7journals, HV2026apa7artiklar)
{
for t in mvbook collection mvcollection proceedings mvproceedings reference mvreference booklet manual unpublished; do
    printf '@%s{V%s, editor = {Allaby, Michael}, title = {Samlat verk}, edition = {2}, publisher = {Förlag}, year = {2001}}\n' "$t" "$t"
done
cat <<'EOF'
@proceedings{Proc, title = {Proceedings of X}, publisher = {ACM}, year = {2019}}
@manual{Man, author = {{R Core Team}}, title = {R}, organization = {R Foundation}, year = {2024}}
@manual{ManSame, author = {{R Foundation}}, title = {R}, organization = {R Foundation}, publisher = {CRAN}, year = {2024}}
@unpublished{Manus, author = {Nielsen, L. M.}, title = {The challenges}, titleaddon = {Unpublished manuscript}, institution = {University of Auckland}, year = {2024}}
@unpublished{Wiki, author = {{Wikipedia}}, title = {Helgon}, year = {2011}}
@book{Utg, author = {Ek, Bo}, title = {Bok}, edition = {Reviderad utgåva}, year = {2001}}
@book{Rev, author = {Ek, Bo}, title = {Bok}, edition = {Revised}, year = {2001}}
@book{Sixth, author = {Ek, Bo}, title = {Bok}, edition = {Sixth Revised Edition 1998}, year = {1998}}
@periodical{Tema, editor = {Gopnik, Alison and Tomasello, Michael}, title = {Philosophical Transactions}, issuetitle = {Life history and learning}, issuesubtitle = {how childhood shapes cognition}, volume = {375}, number = {1803}, publisher = {Royal Society}, year = {2020}}
@periodical{Otitlat, editor = {Watson, Roger}, title = {Journal of Advanced Nursing}, volume = {75}, number = {3}, year = {2019}}
@periodical{Theme, title = {Bedre Skole}, issuetheme = {Den aktive eleven}, volume = {35}, number = {4}, year = {2023}}
@periodical{Tr, title = {Bedre Skole}, title_translation_en = {Better School}, issuetitle = {Den aktive eleven}, volume = {35}, number = {4}, year = {2023}}
@periodical{Bara, title = {Bedre Skole}, volume = {35}, number = {4}, year = {2023}}
@periodical{Acta, title = {Acta Unica}, volume = {1}, number = {2}, year = {2020}}
@periodical{Special, editor = {Haney, Craig}, title = {Law}, titleaddon = {Special issue}, issuetitle = {Capital punishment}, volume = {10}, number = {4}, year = {2004}}
@periodical{BaraAddon, title = {Law}, titleaddon = {Suppl.}, volume = {10}, number = {4}, year = {2004}}
@periodical{UtanTidskrift, volume = {1}, year = {2020}}
@periodical{BaraTema, issuetitle = {Temat}, volume = {1}, year = {2020}}
@book{Ny, author = {Ek, Bo}, title = {Bok}, edition = {Nyuppl.}, year = {2001}}
@book{Jub, author = {Ek, Bo}, title = {Bok}, edition = {Jubileumsupplaga}, year = {2001}}
@periodical{Egen, editor = {Watson, Roger}, title = {Tidskrift}, titleaddon = {Temanummer}, issuetitle = {Temat}, number = {1}, year = {2019}}
@periodical{SortB, editor = {Ek, Bo}, title = {Tidskrift}, issuetitle = {Beta}, number = {1}, year = {2016}}
@periodical{SortA, editor = {Ek, Bo}, title = {Tidskrift}, issuetitle = {Alfa}, number = {2}, year = {2016}}
EOF
} > "$TMP/whole.bib"
wrun() { "$PY" "$BIBBER" -b "$TMP/whole.bib" "$@" 2>/dev/null; }
for t in mvbook collection mvcollection proceedings mvproceedings reference mvreference booklet manual unpublished; do
    check "fristående verk: @$t" "Allaby, M. (Ed.). (2001). *Samlat verk* (2nd ed.). Förlag." "$(wrun --lang en -k "V$t")"
done
check "fristående verk utan upphovsman" "*Proceedings of X*. (2019). ACM." "$(wrun --lang en -k Proc)"
check "manual: organisationen är utgivare" "R Core Team. (2024). *R*. R Foundation." "$(wrun --lang en -k Man)"
check "manual: organisation som är författaren utelämnas" "R Foundation. (2024). *R*. CRAN." "$(wrun --lang en -k ManSame)"
check "opublicerat: beskrivning ur posten och lärosäte" \
    "Nielsen, L. M. (2024). *The challenges* [Unpublished manuscript]. University of Auckland." "$(wrun --lang en -k Manus)"
check "opublicerat: ingen påhittad beskrivning" "Wikipedia. (2011). *Helgon*." "$(wrun --lang sv -k Wiki)"
check "upplaga: 'utgåva' får inget 'uppl.'" "Ek, B. (2001). *Bok* (Reviderad utgåva)." "$(wrun --lang sv -k Utg)"
check "upplaga: ordet mitt i texten räcker" "Ek, B. (1998). *Bok* (Sixth Revised Edition 1998)." "$(wrun --lang en -k Sixth)"
check "upplaga: utan ordet läggs det till" "Ek, B. (2001). *Bok* (Revised ed.)." "$(wrun --lang en -k Rev)"
# Alla former av upplageordet, och ord som bara liknar det
out="$("$PY" - "$BIBBER" 2>&1 <<'PY'
import os
import sys
sys.path.insert(0, os.path.dirname(os.path.abspath(sys.argv[1])))
import bibber as m
m.LANGUAGE = "sv"
har = ["2 uppl.", "2 uppl", "Andra upplagan", "Första upplagan, tredje tryckningen", "Nyuppl.",
       "Jubileumsupplaga", "Reviderad utgåva", "Nyutgåva", "Nynorsk utg.", "3. utgave", "2. udgave",
       "2. opplag", "2. oplag", "2. udg.", "2. oppl.", "2. opl.", "2nd ed.", "2ed.", "2nd edn", "Revised edition.", "Sixth Revised Edition 1998"]
saknar = ["Revised", "Student supplement", "Expedition", "Med supplement", "Limited", "Utgången", "3 rev."]
print([x for x in har if m._edition(x) != x], [x for x in saknar if m._edition(x) != x + " uppl."])
PY
)"
check "upplaga: matris över ordformer" "[] []" "$out"
check "helt nummer en" \
    "Gopnik, A., & Tomasello, M. (Eds.). (2020). Life history and learning: How childhood shapes cognition. *Philosophical Transactions*, *375*(1803)." "$(wrun --lang en -k Tema)"
check "helt nummer sv, utan egen titel" \
    "Watson, R. (Red.). (2019). [Tidskriftsnummer]. *Journal of Advanced Nursing*, *75*(3)." "$(wrun --lang sv -k Otitlat)"
check "helt nummer en, utan egen titel: ingen beteckning" \
    "Watson, R. (Ed.). (2019). *Journal of Advanced Nursing*, *75*(3)." "$(wrun --lang en -k Otitlat)"
check "helt nummer utan redaktör: temat på författarplatsen" \
    "Den aktive eleven [Tidskriftsnummer]. (2023). *Bedre Skole*, *35*(4)." "$(wrun --lang sv -k Theme)"
check "helt nummer utan redaktör och titel" "*Bedre Skole*, *35*(4). (2023)." "$(wrun --lang en -k Bara)"
check "helt nummer: översättningen följer tidskriftens namn, som den översätter" \
    "Den aktive eleven. (2023). *Bedre Skole* [Better School], *35*(4)." "$(wrun --lang en -k Tr)"
check "helt nummer: [Special issue] bara när posten säger det" \
    "Haney, C. (Ed.). (2004). Capital punishment [Special issue]. *Law*, *10*(4)." "$(wrun --lang en -k Special)"
check "helt nummer utan redaktör och titel, sv: beteckningen på författarplatsen" \
    "[Tidskriftsnummer]. (2023). *Bedre Skole*, *35*(4)." "$(wrun --lang sv -k Bara)"
check "helt nummer utan redaktör och titel, egen beteckning" \
    "[Suppl.]. (2004). *Law*, *10*(4)." "$(wrun --lang en -k BaraAddon)"
check "helt nummer utan redaktör och titel sorteras på det som skrivs först" \
    "$(printf 'Proc\nActa')" "$(wrun --lang sv --no-interactive --key-only -q 'Acta Unica' -q 'Proceedings of X')"
check "helt nummer utan tidskriftsnamn: ingen tom kursiv" "Unknown. (2020). Untitled. *1*." "$(wrun --lang en -k UtanTidskrift)"
check "helt nummer med bara tema" "Temat. (2020). *1*." "$(wrun --lang en -k BaraTema)"
check "upplaga: sammansättning på -uppl." "Ek, B. (2001). *Bok* (Nyuppl.)." "$(wrun --lang sv -k Ny)"
check "upplaga: sammansättning på -upplaga" "Ek, B. (2001). *Bok* (Jubileumsupplaga)." "$(wrun --lang sv -k Jub)"
check "helt nummer: postens egen beteckning vinner" \
    "Watson, R. (Red.). (2019). Temat [Temanummer]. *Tidskrift*, (1)." "$(wrun --lang sv -k Egen)"
check "helt nummer: listan sorteras och får suffix efter numrets titel" \
    "$(printf '%s\n%s' "Ek, B. (Red.). (2016a). Alfa [Tidskriftsnummer]. *Tidskrift*, (2)." "Ek, B. (Red.). (2016b). Beta [Tidskriftsnummer]. *Tidskrift*, (1).")" \
    "$(wrun --lang sv --no-interactive -q Beta -q Alfa | grep .)"

# --- Översättare, redaktör till ett verk med författare och originalår (#20;
# UU2026apa7oversatta, UU2026apa7translations, PurdueOWL2026apa7books)
cat > "$TMP/trans.bib" <<'EOF'
@book{Bou, author = {Bouraoui, Nina}, title = {Pojkflickan}, translator = {Björkman, Maria}, publisher = {Elisabeth Grate Bokförlag}, year = {2004}, origdate = {2000}}
@book{Freud, author = {Freud, Sigmund}, editor = {Strachey, James}, translator = {Strachey, James}, title = {Civilization and its discontents}, publisher = {Norton}, year = {2010}, origdate = {1930-05-01}}
@book{Kos, author = {Koselleck, Reinhart}, editor = {Franzel, Sean and Hoffmann, Stefan-Ludwig}, translator = {Franzel, Sean and Hoffmann, Stefan-Ludwig}, title = {Sediments of time}, year = {2018}}
@book{Malory, author = {Malory, Thomas}, editor = {Field, P. J. C.}, title = {Le morte d'Arthur}, publisher = {D. S. Brewer}, year = {2017}}
@book{Bada, author = {Ek, Bo}, editor = {Niemi, Kim}, translator = {Dahl, Eva}, title = {Bok}, edition = {3}, titleaddon = {Ljudbok}, year = {2020}}
@book{Samma2, author = {Ek, Bo}, editor = {Bo Ek}, title = {Bok}, year = {2021}}
@book{Omvant, author = {Freud, Sigmund}, editor = {Strachey, James}, translator = {James Strachey}, title = {Bok}, year = {2011}}
@book{Tva, author = {Freud, Sigmund}, editor = {Strachey, James}, translator = {Strachey, John}, title = {Bok}, year = {2012}}
@book{SomForf, author = {Alm, Ida}, title = {Första}, year = {2018}}
@collection{SomKomp, editor = {Alm, Ida}, editortype = {compiler}, title = {Andra}, year = {2018}}
@collection{SomRed, editor = {Alm, Ida}, title = {Tredje}, year = {2018}}
@book{Komp, author = {Doe, Jane}, editor = {Ek, Bo}, editortype = {compiler}, title = {Bok}, year = {2020}}
@collection{Komp2, editor = {Ek, Bo}, editortype = {compiler}, title = {Samling}, year = {2020}}
@incollection{Komp3, author = {Doe, Jane}, title = {Kapitel}, editor = {Ek, Bo}, editortype = {compiler}, booktitle = {Samling}, pages = {1--9}, year = {2020}}
@collection{Uttalad, editor = {Ek, Bo}, editortype = {editor}, title = {Samling}, year = {2019}}
@book{Cirka, author = {Ek, Bo}, title = {Bok}, year = {2020}, origdate = {1850~}}
@book{Osaker, author = {Ek, Bo}, title = {Bok}, year = {2020}, origdate = {1850%}}
@book{Samma, author = {Ek, Bo}, editor = {Ek, Bo}, title = {Bok}, year = {2020}, origdate = {2020}}
@book{Lotus, title = {The Lotus Sutra}, translator = {Kubo, Tsugunari and Yuyama, Akira}, publisher = {Numata Center}, year = {2007}}
@article{Piaget, author = {Piaget, Jean}, title = {Intellectual evolution}, translator = {Bliss, J. and Furth, H.}, journaltitle = {Human Development}, volume = {15}, number = {1}, pages = {1--12}, year = {1972}, origdate = {1970}, doi = {10.1159/000271225}}
@collection{Vol, editor = {Hulse, Brian and Nesbitt, Nick}, translator = {Annan, Person}, title = {Sounding the virtual}, publisher = {Ashgate}, year = {2010}}
@incollection{Bidima, author = {Bidima, Jean-Godefroy}, title = {Intensity}, translator = {Wiedorn, Michael}, pages = {145--158}, crossref = {Vol}}
@incollection{Utan, author = {Ek, Bo}, title = {Kapitlet}, pages = {1--2}, crossref = {Vol}}
@report{Rap, author = {Ek, Bo}, title = {Rapport}, translator = {Dahl, Eva}, type = {Rapport}, number = {5}, year = {2001}}
@misc{Misc, author = {Ek, Bo}, title = {Sak}, translator = {Dahl, Eva}, year = {2001}}
@inproceedings{Konf, author = {Ek, Bo}, title = {Bidrag}, translator = {Dahl, Eva}, booktitle = {Konferens}, year = {2001}}
@phdthesis{Avh, author = {Ek, Bo}, title = {Avhandling}, translator = {Dahl, Eva}, school = {Karlstads universitet}, year = {2001}, origdate = {1999}}
EOF
trun() { "$PY" "$BIBBER" -b "$TMP/trans.bib" "$@" 2>/dev/null; }
check "översättare sv, originalår" \
    "Bouraoui, N. (2004). *Pojkflickan* (M. Björkman, övers.). Elisabeth Grate Bokförlag. (Originalarbete publicerat 2000)." "$(trun --lang sv -k Bou)"
check "redaktör och översättare i ett, en" \
    "Freud, S. (2010). *Civilization and its discontents* (J. Strachey, Ed. & Trans.). Norton. (Original work published 1930)." "$(trun --lang en -k Freud)"
check "redaktör och översättare i ett, sv" \
    "Freud, S. (2010). *Civilization and its discontents* (J. Strachey, red. & övers.). Norton. (Originalarbete publicerat 1930)." "$(trun --lang sv -k Freud)"
check "redaktör = författare i annan namnform" "Ek, B. (2021). *Bok*." "$(trun --lang sv -k Samma2)"
check "redaktör = översättare i annan namnform" "Freud, S. (2011). *Bok* (J. Strachey, red. & övers.)." "$(trun --lang sv -k Omvant)"
check "redaktör och översättare med samma initial är två personer" "Freud, S. (2012). *Bok* (J. Strachey, Ed.; J. Strachey, Trans.)." "$(trun --lang en -k Tva)"
check "editortype: annan roll än redaktör skrivs inte som Red., parentes" "Doe, J. (2020). *Bok*." "$(trun --lang sv -k Komp)"
check "editortype: annan roll, författarplatsen" "Ek, B. (2020). *Samling*." "$(trun --lang sv -k Komp2)"
check "editortype: annan roll, kapitel" "Doe, J. (2020). Kapitel. In B. Ek, *Samling* (pp. 1–9)." "$(trun --lang en -k Komp3)"
check "editortype: årssuffix när författarleden är lika i utskriften" \
    "$(printf 'Alm, I. (2018a). *Andra*.\nAlm, I. (2018b). *Första*.\nAlm, I. (Red.). (2018). *Tredje*.')" \
    "$(trun --lang sv -k SomForf -k SomKomp -k SomRed | grep -v '^$' | sort)"
check "editortype = editor" "Ek, B. (Ed.). (2019). *Samling*." "$(trun --lang en -k Uttalad)"
check "originalår: cirka skrivs inte som säkert" "Ek, B. (2020). *Bok*. (Originalarbete publicerat 1850~)." "$(trun --lang sv -k Cirka)"
check "originalår: osäkert cirka" "Ek, B. (2020). *Bok*. (Original work published 1850%)." "$(trun --lang en -k Osaker)"
check "två redaktörer som översatt" \
    "Koselleck, R. (2018). *Sediments of time* (S. Franzel & S.-L. Hoffmann, Eds. & Trans.)." "$(trun --lang en -k Kos)"
check "redaktör till verk med författare" \
    "Malory, T. (2017). *Le morte d'Arthur* (P. J. C. Field, Ed.). D. S. Brewer." "$(trun --lang en -k Malory)"
check "redaktör, översättare och upplaga i samma parentes" \
    "Ek, B. (2020). *Bok* (K. Niemi, Red.; E. Dahl, övers.; 3 uppl.) [Ljudbok]." "$(trun --lang sv -k Bada)"
check "redaktör som är författaren och originalår som är året utelämnas" "Ek, B. (2020). *Bok*." "$(trun --lang sv -k Samma)"
check "översättare utan författare: parentesen följer titeln före året" \
    "*The Lotus Sutra* (T. Kubo & A. Yuyama, Trans.). (2007). Numata Center." "$(trun --lang en -k Lotus)"
check "översatt artikel: originalåret efter doi" \
    "Piaget, J. (1972). Intellectual evolution (J. Bliss & H. Furth, Trans.). *Human Development*, *15*(1), 1–12. https://doi.org/10.1159/000271225 (Original work published 1970)." "$(trun --lang en -k Piaget)"
check "översatt kapitel" \
    "Bidima, J.-G. (2010). Intensity (M. Wiedorn, Trans.). In B. Hulse & N. Nesbitt (Eds.), *Sounding the virtual* (pp. 145–158). Ashgate." "$(trun --lang en -k Bidima)"
lacks "volymens översättare tillskrivs inte kapitlet" "Annan" "$(trun --lang en -k Utan)"
check "översatt rapport" "Ek, B. (2001). *Rapport* (E. Dahl, övers.; Rapport 5)." "$(trun --lang sv -k Rap)"
check "översatt @misc" "Ek, B. (2001). *Sak* (E. Dahl, övers.)." "$(trun --lang sv -k Misc)"
check "översatt konferensbidrag" "Ek, B. (2001). Bidrag (E. Dahl, övers.). I *Konferens*." "$(trun --lang sv -k Konf)"
check "översatt avhandling" \
    "Ek, B. (2001). *Avhandling* (E. Dahl, övers.) [Doktorsavhandling, Karlstads universitet]. (Originalarbete publicerat 1999)." "$(trun --lang sv -k Avh)"

# Version, diarienummer och konferens
cat > "$TMP/uppg.bib" <<'BIB'
@software{Ant, author = {Anthony, L.}, year = {2022}, title = {AntConc}, version = {4.2.0},
  publisher = {Waseda Universitet}, url = {https://example.org/antconc}}
@software{Vprefix, author = {Ek, Bo}, year = {2020}, title = {Verktyg}, version = {v2.16}, titleaddon = {Mobilapp}}
@software{Utan, author = {Ek, Bo}, year = {2020}, title = {Verktyg}}
@software{Delvis, author = {Ek, Bo}, year = {2020}, title = {Verktyg 14.0}, version = {4.0}}
@dataset{Data, author = {Ek, Bo}, year = {2020}, title = {Data}, version = {2}, publisher = {Zenodo}}
@manual{Man, author = {Ek, Bo}, year = {2020}, title = {Handbok}, version = {1.8-3}, edition = {2}}
@manual{ManTitel, author = {Ek, Bo}, year = {2020}, title = {Handbok (version 9.17)}, version = {9.17}}
@misc{Preprint, author = {Ek, Bo}, year = {2020}, title = {Preprint}, version = {3}}
@misc{Beslut, author = {{Skolinspektionen}}, year = {2012}, title = {Beslut om yoga}, number = {Dnr 41-2012:2569}, titleaddon = {Beslut}}
@misc{AnnatNr, author = {Ek, Bo}, year = {2012}, title = {Sak}, number = {17}}
@unpublished{Konf, author = {Ek, Bo}, year = {2010}, title = {Bidrag}, titleaddon = {Konferensbidrag},
  eventtitle = {NARST annual conference}, venue = {Philadelphia}, location = {Boston}, url = {https://example.org/k}}
@misc{KonfMisc, author = {Ek, Bo}, year = {2010}, title = {Bidrag}, eventtitle = {Dagen}}
@unpublished{Ort, author = {Ek, Bo}, year = {2010}, title = {Manus}, venue = {Lund}}
@inproceedings{Volym, author = {Ek, Bo}, year = {2010}, title = {Bidrag}, booktitle = {Volymen}, eventtitle = {Dagen}, venue = {Lund}}
BIB
urun() { "$PY" "$BIBBER" -b "$TMP/uppg.bib" "$@" 2>/dev/null; }
check "programvara sv (UU2026apa7programvara)" \
    "Anthony, L. (2022). *AntConc* (Version 4.2.0) [Programvara]. Waseda Universitet. https://example.org/antconc" "$(urun --lang sv -k Ant)"
contains "programvara en (UU2026apa7software)" "*AntConc* (Version 4.2.0) [Computer software]." "$(urun --lang en -k Ant)"
check "programvara: v-prefix bort, egen beskrivning vinner" "Ek, B. (2020). *Verktyg* (Version 2.16) [Mobilapp]." "$(urun --lang sv -k Vprefix)"
check "programvara utan version" "Ek, B. (2020). *Verktyg* [Programvara]." "$(urun --lang sv -k Utan)"
check "version: 4.0 är inte samma som 14.0 i titeln" "Ek, B. (2020). *Verktyg 14.0* (Version 4.0) [Programvara]." "$(urun --lang sv -k Delvis)"
check "dataset med version" "Ek, B. (2020). *Data* (Version 2) [Dataset]. Zenodo." "$(urun --lang en -k Data)"
check "manual: upplaga och version, ingen påhittad beskrivning" "Ek, B. (2020). *Handbok* (2 uppl.; Version 1.8-3)." "$(urun --lang sv -k Man)"
check "version som står i titeln upprepas inte" "Ek, B. (2020). *Handbok (version 9.17)*." "$(urun --lang sv -k ManTitel)"
check "preprintets version skrivs inte ut" "Ek, B. (2020). *Preprint*." "$(urun --lang sv -k Preprint)"
check "diarienummer efter titeln (LUB2026apa7ovrigt)" "Skolinspektionen. (2012). *Beslut om yoga* (Dnr 41-2012:2569) [Beslut]." "$(urun --lang sv -k Beslut)"
check "annat nummer skrivs inte ut" "Ek, B. (2012). *Sak*." "$(urun --lang sv -k AnnatNr)"
check "konferensbidrag (UU2026apa7konferens)" \
    "Ek, B. (2010). *Bidrag* [Konferensbidrag]. NARST annual conference, Philadelphia. https://example.org/k" "$(urun --lang sv -k Konf)"
check "konferens utan plats, @misc" "Ek, B. (2010). *Bidrag*. Dagen." "$(urun --lang sv -k KonfMisc)"
check "plats utan konferens skrivs inte ut" "Ek, B. (2010). *Manus*." "$(urun --lang sv -k Ort)"
check "publicerad konferensvolym är oförändrad" "Ek, B. (2010). Bidrag. I *Volymen*." "$(urun --lang sv -k Volym)"

# Klamrade ord behåller sin skrivning, var i titeln de än står
cat > "$TMP/klamrar.bib" <<'BIB'
@misc{Forst, author = {Ek, Bo}, year = {2020}, title = {{shiny}: ett ramverk}}
@misc{Kolon, author = {Ek, Bo}, year = {2020}, title = {om verktyg: {ggplot2} i bruk}}
@misc{Under, author = {Ek, Bo}, year = {2020}, title = {verktyg}, subtitle = {{iOS} i skolan}}
@misc{Oklamrad, author = {Ek, Bo}, year = {2020}, title = {shiny: ett ramverk}}
@misc{Dubbel, author = {Ek, Bo}, year = {2020}, title = {{{shiny}: ett ramverk}}}
@misc{Citat, author = {Ek, Bo}, year = {2020}, title = {\enquote{{shiny}} i bruk}}
@misc{CitatOklamrad, author = {Ek, Bo}, year = {2020}, title = {\emph{shiny} i bruk}}
@misc{Accent, author = {Ek, Bo}, year = {2020}, title = {{\'e}cole}}
@incollection{Bok, author = {Ek, Bo}, year = {2020}, title = {Kapitel}, booktitle = {{knitr} i praktiken}}
BIB
krun() { "$PY" "$BIBBER" -b "$TMP/klamrar.bib" --lang sv -k "$1" 2>/dev/null; }
check "klamrat ord först i titeln" "Ek, B. (2020). *shiny: Ett ramverk*." "$(krun Forst)"
check "klamrat ord efter kolon" "Ek, B. (2020). *Om verktyg: ggplot2 i bruk*." "$(krun Kolon)"
check "klamrat ord först i undertiteln" "Ek, B. (2020). *Verktyg: iOS i skolan*." "$(krun Under)"
check "oklamrat ord får versal" "Ek, B. (2020). *Shiny: Ett ramverk*." "$(krun Oklamrad)"
check "klamrad accent är inget skyddat ord" "Ek, B. (2020). *École*." "$(krun Accent)"
check "klamrat ord i boktiteln" "Ek, B. (2020). Kapitel. I *knitr i praktiken*." "$(krun Bok)"
check "klamrat ord i en helt klamrad titel" "Ek, B. (2020). *shiny: Ett ramverk*." "$(krun Dubbel)"
contains "klamrat ord inne i ett kommando" "shiny" "$(krun Citat)"
lacks "klamrat ord inne i ett kommando får inte versal" "Shiny" "$(krun Citat)"
contains "kommandots egna klamrar skyddar inte" "Shiny" "$(krun CitatOklamrad)"
# Versionen: värde | titel | typ | väntad parentes ('-' = ingen)
i=0; : > "$TMP/ver.bib"; : > "$TMP/ver.txt"
while IFS='|' read -r v t typ want; do
    i=$((i+1)); echo "@$typ{V$i, author = {Ek, Bo}, year = {2020}, title = {$t}, version = {$v}}" >> "$TMP/ver.bib"
    printf '%s|%s|%s|%s|%s\n' "V$i" "$v" "$t" "$typ" "$want" >> "$TMP/ver.txt"
done <<'MATRIS'
4.2.0|Verktyg|software|(Version 4.2.0)
v4.2|Verktyg|software|(Version 4.2)
v. 4.2|Verktyg|software|(Version 4.2)
ver. 2.1|Verktyg|software|(Version 2.1)
Version 2.1|Verktyg|software|(Version 2.1)
Version januari 2024|Verktyg|software|(Version januari 2024)
vinter 2024|Verktyg|software|(Version vinter 2024)
2|ggplot2|software|(Version 2)
2|Verktyg v2beta|software|(Version 2)
1.8|Verktyg 1.8-3|software|(Version 1.8)
4.0|Verktyg 14.0|software|(Version 4.0)
4.0|Verktyg 4.0.1|software|(Version 4.0)
2.16|Data (release v2.16)|software|-
9.17|Handbok (version 9.17)|manual|-
2.0.0|Semantic Versioning 2.0.0|manual|-
3|Handbok 3.|manual|-
1|Data|dataset|-
1.0|Data|dataset|-
1.1|Data|dataset|(Version 1.1)
1.0|Verktyg|software|(Version 1.0)
3|Preprint|misc|-
MATRIS
while IFS='|' read -r k v t typ want; do
    got="$("$PY" "$BIBBER" -b "$TMP/ver.bib" --lang sv -k "$k" 2>/dev/null)"
    if [ "$want" = "-" ]; then lacks "version '$v' i '$t' ($typ): skrivs inte ut" "* (Version" "$got"
    else contains "version '$v' i '$t' ($typ)" "$want" "$got"; fi
done < "$TMP/ver.txt"

# --- amerikanska lagar: lagrummet i location (PurdueOWLndapa7legal)
cat > "$TMP/uslag.bib" <<'BIB'
@legislation{ADA, title = {Americans With Disabilities Act of 1990}, date = {1990}, location = {42 U.S.C. \S{} 12101 et seq.}}
@legislation{Rights, author = {{U.S. Congress}}, title = {{Civil Rights Act of 1964}}, year = {1964}, location = {42 U.S.C. § 2000e}, url = {https://example.org/}}
@legislation{UtanAr, title = {Civil Rights Act of 1964}, location = {42 U.S.C. § 2000e et seq.}}
@legislation{Ort, author = {{Riksdagen}}, title = {Utan nummer}, year = {1990}, location = {Stockholm}}
@legislation{Svensk, number = {1998:808}, title = {Miljöbalk}, year = {1998}, location = {11120 Stockholm}}
BIB
urun() { "$PY" "$BIBBER" -b "$TMP/uslag.bib" --lang en -k "$1" 2>/dev/null; }
check "US-lag: Purdues exempel" "Americans With Disabilities Act of 1990, 42 U.S.C. § 12101 *et seq*. (1990)." "$(urun ADA)"
check "US-lag: upphovet skrivs inte ut, länken sist" "Civil Rights Act of 1964, 42 U.S.C. § 2000e (1964). https://example.org/" "$(urun Rights)"
check "US-lag: utan år, en punkt" "Civil Rights Act of 1964, 42 U.S.C. § 2000e *et seq*." "$(urun UtanAr)"
check "US-lag: en ort är inget lagrum" "Riksdagen. *Utan nummer*." "$(urun Ort)"
cat > "$TMP/lagordning.bib" <<'BIB'
@legislation{LaA, author = {{U.S. Congress}}, title = {Aardvark Act zork}, year = {1964}, location = {42 U.S.C. § 1}, title_translation_sv = {Jordsvinslagen}, titleaddon = {Utdrag}}
@report{LaR, author = {{U.S. Congress}}, title = {Alpha report zork}, year = {1964}}
@book{LaM, author = {Miller, Bo}, title = {Boken zork}, year = {1964}}
@legislation{LaS, author = {{Alfa myndighet}}, number = {1949:105}, title = {Tryckfrihetsförordning zork (1949:105)}, year = {1949}}
@legislation{LaT, number = {2010:800}, title = {Alkohollag zork}, year = {2010}}
@book{LaZ, author = {Smith, Bo}, title = {Boken zork}, year = {1964}}
@legislation{LaU, author = {{Riksdagen}}, title = {Utan nummer zork}, year = {1990}}
BIB
check "lagar sorteras på det de börjar med" "Aardvark Act zork [Jordsvinslagen] [Utdrag], 42 U.S.C. § 1 (1964).
Miller, B. (1964). *Boken zork*.
Riksdagen. *Utan nummer zork*.
SFS 1949:105. *Tryckfrihetsförordning zork*.
SFS 2010:800. *Alkohollag zork*.
Smith, B. (1964). *Boken zork*.
U.S. Congress. (1964). *Alpha report zork*." "$("$PY" "$BIBBER" -b "$TMP/lagordning.bib" --lang sv -q 'aardvark|alpha|miller|tryckfrihetsförordning|alkohollag|smith|nummer' 2>/dev/null | sed '/^$/d')"
check "US-lag: med nummer gäller den svenska formen" "SFS 1998:808. *Miljöbalk*." "$(urun Svensk)"
cat > "$TMP/tecken.bib" <<'BIB'
@misc{Tecken, author = {Ek, Bo}, year = {2020}, title = {A \S{} 1, \S 2, \S\S{} 3--4, \P{} 5, \copyright{} 6, \pounds 7 och \SS}}
BIB
contains "LaTeX-tecken faller inte bort" "A § 1, § 2, §§ 3–4, ¶ 5, © 6, £ 7 och" \
    "$("$PY" "$BIBBER" -b "$TMP/tecken.bib" --lang sv -k Tecken 2>/dev/null)"
# Chicago: programvara utan månad och konferensnamn
cat > "$TMP/chisoft.bib" <<'BIB'
@software{Ar, author = {Ek, Bo}, year = {2018}, title = {Verktyg}, version = {1.1}, url = {https://example.org}}
@software{Forlag, author = {Alm, Bo}, year = {2018}, title = {Verktyg}, version = {1.1}, publisher = {Waseda}}
@software{Orig, author = {Bok, Bo}, year = {2018}, origdate = {2001}, title = {Verktyg}, version = {1.1}}
@software{Dag, author = {Dahl, Bo}, date = {2018-05-03}, title = {Verktyg}, version = {1.1}}
@software{Manad, author = {Eng, Bo}, year = {2018}, month = {may}, title = {Verktyg}, version = {1.1}}
@software{Status, author = {Falk, Bo}, year = {2018}, title = {Verktyg}, version = {1.1}, pubstate = {released}}
@software{Titel, author = {Gran, Bo}, year = {2018}, title = {Just, Released. Again}, langid = {english}}
@software{UtanAr, author = {Hed, Bo}, title = {Just, Released. Again}, langid = {english}}
@software{Kommande, author = {Hof, Bo}, year = {forthcoming}, title = {Just, Released. Again}, langid = {english}}
@software{Varen, author = {Hult, Bo}, year = {2018}, month = {Spring}, title = {Verktyg}}
@software{ForlagDag, author = {Hym, Bo}, date = {2018-05-03}, title = {Verktyg}, publisher = {Waseda}}
@software{Anonym, date = {2018-05-03}, title = {Verktyg}, publisher = {Jara}}
@software{Arstid, author = {Kull, Bo}, date = {2018-21}, title = {Verktyg}}
@unpublished{Gemen, author = {Ivar, Bo}, year = {2008}, title = {Bidrag}, eventtitle = {annual meeting of the Society}, venue = {Oslo}}
@unpublished{Konf, author = {Holm, Bo}, year = {2008}, title = {Bidrag}, eventtitle = {The Scottish Experience of UNESCO}, venue = {Oslo}}
BIB
softexp='Alm, Bo. 2018. *Verktyg*. V. 1.1. Waseda.
Bok, Bo. (2001) 2018. *Verktyg*. V. 1.1.
Dahl, Bo. 2018. *Verktyg*. V. 1.1. Released May 3.
Ek, Bo. 2018. *Verktyg*. V. 1.1. https://example.org.
Eng, Bo. 2018. *Verktyg*. V. 1.1. Released May.
Falk, Bo. 2018. *Verktyg*. V. 1.1. Released.
Gran, Bo. 2018. *Just, Released. Again*.
Hed, Bo. n.d. *Just, Released. Again*.
Hof, Bo. forthcoming. *Just, Released. Again*. Forthcoming.
Holm, Bo. 2008. “Bidrag.” The Scottish Experience of UNESCO, Oslo.
Hult, Bo. 2018. *Verktyg*.
Hym, Bo. 2018. *Verktyg*. Waseda, released May 3.
Ivar, Bo. 2008. “Bidrag.” Annual meeting of the Society, Oslo.
Jara. 2018. *Verktyg*. Released May 3.
Kull, Bo. 2018. *Verktyg*. Released Spring.'
check "chicago: 'released' bara före ett datum, konferensnamnets versaler" "$softexp" \
    "$("$PY" "$BIBBER" --style chicago --lang en -b "$TMP/chisoft.bib" -k Ar -k Forlag -k Orig -k Dag -k Manad -k Status -k Titel -k Konf -k UtanAr -k Kommande -k Varen -k ForlagDag -k Gemen -k Anonym -k Arstid 2>/dev/null | sed '/^$/d')"
check "chicago: en ensam post går samma väg" "Ek, Bo. 2018. *Verktyg*. V. 1.1. https://example.org." \
    "$("$PY" "$BIBBER" --style chicago --lang en -b "$TMP/chisoft.bib" -k Ar 2>/dev/null)"

# --- --open: posten öppnas i systemets program (#42) ---
# open/xdg-open ersätts av ett skript i PATH som loggar argumenten; inget program startas.
mkdir -p "$TMP/fakebin" "$TMP/lib/pdf" "$TMP/kopia/pdf" "$TMP/lank"
for prog in open xdg-open; do
    printf '#!/bin/sh\nprintf "%%s\\n" "$@" >> "$OPENLOG"\nexit "${OPENEXIT:-0}"\n' > "$TMP/fakebin/$prog"
    chmod +x "$TMP/fakebin/$prog"
done
export OPENLOG="$TMP/open.log"
touch "$TMP/lib/pdf/a.pdf" "$TMP/lib/pdf/b b.pdf" "$TMP/lib/pdf/nr:1;x.pdf" "$TMP/lib/pdf/nummer.pdf" "$TMP/lib/pdf/Ek: Del 1: Metod.pdf" "$TMP/lib/pdf/Ek; Bok.pdf" "$TMP/kopia/pdf/a.pdf"
cat > "$TMP/lib/open.bib" <<EOF
@book{Rel, title = {T}, file = {:pdf/a.pdf:PDF}}
@book{Ren, title = {T}, file = {pdf/b b.pdf}}
@book{Abs, title = {T}, file = {:$TMP/lib/pdf/a.pdf:PDF}, ids = {Gammal}}
@book{Skydd, title = {T}, file = {Not:pdf/nr\\:1\\;x.pdf:PDF}}
@book{Flera, title = {T}, file = {:pdf/borta.pdf:PDF;:pdf/b b.pdf:PDF;:pdf/a.pdf:PDF}}
@book{Borta, title = {T}, file = {:pdf/borta.pdf:PDF}, crossref = {Nr}}
@book{Kolon, title = {T}, file = {pdf/Ek: Del 1: Metod.pdf}}
@book{Semikolon, title = {T}, file = {pdf/Ek; Bok.pdf}}
@book{Blandat, title = {T}, file = {pdf/Ek: Del 1: Metod.pdf;:pdf/a.pdf:PDF}}
@book{Katalog, title = {T}, file = {:pdf:PDF}}
@book{Utan, title = {T}}
@periodical{Nr, title = {Tidskrift}, year = {2020}, file = {:pdf/nummer.pdf:PDF}}
@article{Barn, title = {T}, crossref = {Nr}}
EOF
cp "$TMP/lib/open.bib" "$TMP/kopia/open.bib"
ln -s "$TMP/lib/open.bib" "$TMP/lank/open.bib"
opn() { # bibfil, argument…; ger exitkoden, det öppnade, stdout och stderr
    : > "$OPENLOG"
    PATH="$TMP/fakebin:$PATH" "$PY" "$BIBBER" --lang sv --open -b "$@" > "$TMP/open.out" 2> "$TMP/open.err"
    printf '%s|%s|%s|%s' "$?" "$(cat "$OPENLOG")" "$(cat "$TMP/open.out")" "$(cat "$TMP/open.err")"
}
L="$TMP/lib/open.bib"; D="$TMP/lib/pdf"
check "open: relativ sökväg räknas från .bib-filen" "0|$D/a.pdf|$D/a.pdf|" "$(opn "$L" -k Rel)"
check "open: ren sökväg med blanksteg" "0|$D/b b.pdf|$D/b b.pdf|" "$(opn "$L" -k Ren)"
check "open: absolut sökväg, via alias" "0|$D/a.pdf|$D/a.pdf|" "$(opn "$L" -k Gammal)"
check "open: skyddade tecken i sökvägen" "0|$D/nr:1;x.pdf|$D/nr:1;x.pdf|" "$(opn "$L" -k Skydd)"
check "open: ren sökväg med flera kolon" "0|$D/Ek: Del 1: Metod.pdf|$D/Ek: Del 1: Metod.pdf|" "$(opn "$L" -k Kolon)"
check "open: ren sökväg med semikolon" "0|$D/Ek; Bok.pdf|$D/Ek; Bok.pdf|" "$(opn "$L" -k Semikolon)"
check "open: ren sökväg med kolon bland flera filer" "0|$D/Ek: Del 1: Metod.pdf|$D/Ek: Del 1: Metod.pdf
Fler länkade filer: pdf/a.pdf|" "$(opn "$L" -k Blandat)"
check "open: första filen som finns, de andra nämns" \
    "0|$D/b b.pdf|$D/b b.pdf
Fler länkade filer: pdf/borta.pdf, pdf/a.pdf|" "$(opn "$L" -k Flera)"
check "open: förälderns fil när posten saknar egen" \
    "0|$D/nummer.pdf|$D/nummer.pdf (Barn har ingen egen fil; det här är filen för Nr)|" "$(opn "$L" -k Barn)"
check "open: egen fil som saknas ersätts inte av förälderns" \
    "1|||Filen för Borta finns inte eller är ingen fil: $D/borta.pdf" "$(opn "$L" -k Borta)"
check "open: en katalog är ingen fil" "1|||Filen för Katalog finns inte eller är ingen fil: $D" "$(opn "$L" -k Katalog)"
check "open: ingen länkad fil" "1|||Utan har ingen länkad fil." "$(opn "$L" -k Utan)"
check "open: okänd nyckel, de andra öppnas" \
    "1|$D/a.pdf|$D/a.pdf|Hittade ingen referens med key 'Finnsej'." "$(opn "$L" -k Rel Finnsej)"
check "open: samma innehåll i en annan katalog (samma cache)" \
    "0|$TMP/kopia/pdf/a.pdf|$TMP/kopia/pdf/a.pdf|" "$(opn "$TMP/kopia/open.bib" -k Rel)"
RD="$("$PY" -c 'import os, sys; print(os.path.realpath(sys.argv[1]))' "$D")"
check "open: symlänkad .bib-fil, målets katalog" "0|$RD/a.pdf|$RD/a.pdf|" "$(opn "$TMP/lank/open.bib" -k Rel)"
check "open: varje post från sin egen .bib-fil" "0|$D/a.pdf|$D/a.pdf|" "$(opn "$TMP/main.bib" -b "$L" -k Rel)"
contains "open: programmet misslyckas" "1|$D/a.pdf||Kunde inte öppna $D/a.pdf (" "$(OPENEXIT=3 opn "$L" -k Rel)"
check "open: kräver en nyckel" "2" "$(opn "$L" Rel | cut -d'|' -f1)"
check "open: inte med -f bib" "2" "$(opn "$L" -k Rel -f bib | cut -d'|' -f1)"
check "open: referensen är oförändrad utan --open" "" \
    "$(: > "$OPENLOG"; PATH="$TMP/fakebin:$PATH" "$PY" "$BIBBER" -b "$L" -k Rel >/dev/null 2>&1; cat "$OPENLOG")"
out="$("$PY" - "$BIBBER" "$L" <<'PY' 2>&1
import importlib.machinery, importlib.util, sys
loader = importlib.machinery.SourceFileLoader("bibber", sys.argv[1])
m = importlib.util.module_from_spec(importlib.util.spec_from_loader("bibber", loader))
loader.exec_module(m)
m.LANGUAGE = "sv"
m.load_bibtex([sys.argv[2]])
opened, searched = [], []
m._launch = opened.append
m.search_entries = searched.append
m.last_shown_results = [{"key": "Utan"}, {"key": "Rel"}]
m._ensure_interactive_imports()
lines = iter(["öppna 2", "open 2", "open 1", "open 9", "open access", "avsluta"])
m.PromptSession = lambda **k: type("S", (), {"prompt": lambda self, p: next(lines)})()
m.interactive_shell()
print(len(opened), searched)
PY
)"
check "open: kommandot i det interaktiva läget; 'open access' är en sökning" "Fil öppnad: $D/a.pdf
Fil öppnad: $D/a.pdf
Utan har ingen länkad fil.
Ogiltigt index.
Avslutar...
2 ['open access']" "$(printf '%s\n' "$out" | sed '/^$/d')"

printf 'PASS=%d FAIL=%d\n' "$PASS" "$FAIL"
[ "$FAIL" -eq 0 ]
