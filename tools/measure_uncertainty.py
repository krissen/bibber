#!/usr/bin/env python3
"""Mäter osäkerhetsregler för flersökning mot ett riktigt bibliotek (bibber#38).

Körs från repot med repots venv:

    .venv/bin/python tools/measure_uncertainty.py [fil.bib]

Utan argument används standardbiblioteket (bibber.default_bib_file()). Biblioteket
läses bara; cachen skrivs till en tillfällig katalog (tempfile), aldrig i repot.

Sökningarna byggs i grupper:

  * hel:      acceptansexemplen ur #38 plus mekaniskt konstruerade sökningar ur
              poster (efternamn + år + första titelordet över fyra tecken),
  * halv:     samma poster utan år eller utan titelord -- svårare sökningar
              där topplaceringen oftare är fel,
  * tvetydig: medvetet tvetydiga sökningar (ingen rätt nyckel; bara
              flaggandelen räknas).

Urvalet är fast (frö 38) och skrivs ut, så en körning går att upprepa.

För varje kandidatregel räknas:

  * flaggade: hur många sökningar regeln skulle göra interaktiva eller hoppa över,
  * falska larm: flaggad trots att rätt post ligger först och är unik (tvåan har
    lägre poäng) -- den enda sortens flagga som är ett rent fel,
  * äkta tvetydigheter: flaggad, rätt post först, men tvåan har samma poäng --
    rätt post vann på tiebreak, inte på poäng,
  * fångade: flaggad och fel post först (regeln gjorde rätt),
  * missar: fel post först men ej flaggad.

"Rätt post först" jämförs med den post sökningen byggdes ur. Två poster av samma
författare och år räknas därför som miss respektive fångad även när de är syskon.
"""
import os
import random
import sys
import tempfile

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
# Cache i en tillfällig katalog som tas bort när processen avslutas: verktyget
# ska inte skriva i repot eller arbetsytans .grunt-tmp, och inte lämna skräp.
_CACHE = tempfile.TemporaryDirectory(prefix="bibber-measure-")
os.environ.setdefault("BIBBER_CACHE_DIR", _CACHE.name)
sys.path.insert(0, ROOT)

import bibber

SEED = 38
N_CONSTRUCTED = 60
EXAMPLES = [
    ("brömssen 2007 reflections", "Bromssen2007"),
    ("jahnke 2021 altare", "Jahnke2021"),
    ("jonsson persson 2006 årskurs", "Jonsson2006"),
]
AMBIGUOUS = ["jahnke 2023", "niemi", "religion 2020", "svenska kyrkan", "kapitel"]


def _fold(text):
    """Gemener utan diakriter, samma vikning som bibber använder."""
    return bibber._without_diacritics(text)


def _exact_terms_unfolded(idx, qterms):
    """Antal exakt matchande termer UTAN diakritisk vikning.

    Alternativregeln A jämförs mot bibbers egen _exact_terms (som viker
    diakriter); den här varianten finns bara för att mäta skillnaden.
    """
    entry = list(bibber.bib_data.values())[idx]
    combined = dict(bibber.processed_entries_cache)[idx]
    n = 0
    for term in qterms:
        if term.isdigit():
            if term == bibber._entry_year(entry):
                n += 1
        elif term in combined:
            n += 1
    return n


def _rules():
    """Kandidatregler: namn -> funktion(qterms, top2).

    top2 är de två bästa (idx, poäng) ur _score_entries. Regel B är den som
    är implementerad i bibber (bibber._uncertain), och A2 använder bibbers
    egen exakthetsfunktion (_exact_terms); de andra är jämförelser som
    mätningen ska kunna döma ut.
    """

    def not_all_exact(qterms, top2):
        return bibber._exact_terms(top2[0][0], qterms) < len(qterms)

    def all_exact_unfolded(qterms, top2):
        return _exact_terms_unfolded(top2[0][0], qterms) < len(qterms)

    def issue_base(qterms, top2):
        # den skeppade regeln, mätt som den är
        return bibber._uncertain(qterms, top2)

    def margin10(qterms, top2):
        return not_all_exact(qterms, top2) or top2[0][1] - _second(top2) < 10

    def relative90(qterms, top2):
        return not_all_exact(qterms, top2) or _second(top2) >= 0.9 * top2[0][1]

    return [
        ("A: bara icke-exakt, ovikt", all_exact_unfolded),
        ("A2: icke-exakt, vikta diakriter", not_all_exact),
        ("B: #38-bas (tie)", issue_base),
        ("C: marginal < 10 poäng", margin10),
        ("D: tvåan >= 90 % av toppen", relative90),
    ]


def _construct_queries():
    """Konstruerade sökningar ur poster med fast frö: (grupp, sökning, nyckel)."""
    candidates = []
    for key, entry in bibber.bib_data.items():
        author = entry.get("author", "")
        year = entry.get("year", "")
        title = entry.get("title", "")
        if not author or not year.isdigit() or len(year) != 4:
            continue
        first = author.split(" and ")[0]
        surname = first.split(",")[0].strip()
        words = surname.strip("{}").split()
        surname = words[-1] if words else ""
        words = [w.strip("{}.,:;?!") for w in title.split()]
        word = next((w for w in words if len(w) > 4), "")
        if surname and word:
            candidates.append((surname, year, word, key))
    candidates.sort()
    picked = random.Random(SEED).sample(candidates, min(N_CONSTRUCTED, len(candidates)))
    out = []
    for surname, year, word, key in picked:
        out.append(("hel", f"{surname} {year} {word}", key))
        out.append(("halv", f"{surname} {word}", key))
        out.append(("halv", f"{surname} {year}", key))
    return out


def _second(top2):
    """Andra träffens poäng, eller 0.0 när sökningen bara har en träff."""
    return top2[1][1] if len(top2) > 1 else 0.0


def _measure(rows):
    keys = list(bibber.bib_data.keys())
    measured = []
    for group, q, expected in rows:
        qterms = bibber._query_terms([q])
        if not qterms:
            print(f"Sökningen hoppas över (inga söktermer): {q!r}")
            continue
        scored = bibber._score_entries(qterms)
        if not scored:
            print(f"Sökningen hoppas över (biblioteket har inga poster): {q!r}")
            continue
        top_idx, top_score = scored[0]
        top2 = scored[:2]
        rank = None
        if expected:
            rank = next((i + 1 for i, (idx, _s) in enumerate(scored)
                         if keys[idx] == expected), None)
        measured.append({
            "group": group,
            "query": q,
            "expected": expected,
            "top_key": keys[top_idx],
            "top_idx": top_idx,
            "top": top_score,
            "second": _second(top2),
            "top2": top2,
            "exact": _exact_terms_unfolded(top_idx, qterms),
            "exact_folded": bibber._exact_terms(top_idx, qterms),
            "n_terms": len(qterms),
            "rank": rank,
        })
    return measured


def _table(measured, group):
    known = [m for m in measured if m["expected"] and m["group"] == group]
    if not known:
        return
    right_first = sum(1 for m in known if m["top_key"] == m["expected"])
    in_top5 = sum(1 for m in known if m["rank"] is not None and m["rank"] <= 5)
    print(f"\n== {group}: rätt post först {right_first}/{len(known)}, "
          f"i topp 5 {in_top5}/{len(known)}")
    print(f"{'Regel':<28} {'flaggade':>12} {'falska larm':>11} "
          f"{'äkta tvetyd.':>12} {'fångade':>8} {'missar':>7}")
    for name, rule in _rules():
        flagged = alarms = ties = caught = misses = 0
        for m in known:
            f = rule(bibber._query_terms([m["query"]]), m["top2"])
            flagged += f
            if m["top_key"] == m["expected"]:
                if f and m["second"] < m["top"]:
                    alarms += 1
                elif f:
                    ties += 1
            elif f:
                caught += 1
            else:
                misses += 1
        print(f"{name:<28} {flagged:>4}/{len(known):<3} "
              f"{100 * flagged / len(known):>4.0f}% {alarms:>11} {ties:>12} "
              f"{caught:>8} {misses:>7}")


def main():
    path = sys.argv[1] if len(sys.argv) > 1 else bibber.default_bib_file()
    if not path or not os.path.isfile(os.path.expanduser(path)):
        print(f"Hittar inget bibliotek: {path!r}", file=sys.stderr)
        return 2
    bibber.load_bibtex(os.path.expanduser(path))
    bibber._prepare_processed_entries()
    print(f"Bibliotek: {path} ({len(bibber.bib_data)} poster), frö {SEED}, "
          f"{N_CONSTRUCTED} poster -> hel + två halva sökningar var")

    rows = []
    examples = [(q, key) for q, key in EXAMPLES if key in bibber.bib_data]
    if len(examples) < len(EXAMPLES):
        missing = ", ".join(key for _q, key in EXAMPLES if key not in bibber.bib_data)
        print(f"Acceptansexemplen hoppas över (nycklarna finns inte i biblioteket): "
              f"{missing}")
    rows += [("hel", q, key) for q, key in examples]
    rows += _construct_queries()
    measured = _measure(rows)

    print("\nUrval (hel, och de halva som byggdes ur samma poster):")
    for m in measured[:1 + 3 * N_CONSTRUCTED]:
        print(f"  [{m['group']:<4}] {m['query']:<38} -> {m['expected']}")

    _table(measured, "hel")
    _table(measured, "halv")

    amb = _measure([("tvetydig", q, None) for q in AMBIGUOUS])
    print(f"\n== tvetydiga: flaggade per regel (av {len(amb)})")
    for name, rule in _rules():
        n = sum(1 for m in amb
                if rule(bibber._query_terms([m["query"]]), m["top2"]))
        print(f"  {name:<28} {n}/{len(amb)}")
    for m in amb:
        print(f"  [?] {m['query']:<38} top={m['top_key']:<28} "
              f"poäng={m['top']:5.1f} tvåa={m['second']:5.1f}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
