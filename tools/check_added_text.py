#!/usr/bin/env python3
"""Vad en CSL-stil skriver som posten inte säger.

Sätter alla poster i en .bib-fil och räknar de ord i referensen som inte finns
i postens (eller crossref-förälderns) fält. Formens egna ord ("edited by") och
ord som posttypen eller ett datum säger står i FORM; allt annat är ett påstående
utan täckning och ger exitkod 1. Tal prövas inte: sidintervall kortas (165–84),
upplagor blir ordningstal och årssuffix läggs till.

Användning: .venv/bin/python tools/check_added_text.py [FIL.bib …] [--style chicago] [--all]
Utan fil läses standardfilen. Utdata: antal, ordet och upp till tre nycklar.
--all skriver också formens ord, för att läsa in en ny stil.
"""
import argparse
import collections
import re
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
import bibber
import bibber_csl

FORM = {
    "a", "accessed", "al", "and", "april", "august", "b", "by", "c", "chap", "d", "december",
    "doi", "ed", "edited", "eds", "et", "february", "https", "in", "january", "july", "june",
    "licentiate", "manuscript", "march", "master", "may", "n", "no", "nos", "november",
    "october", "org", "paper", "phd", "presented", "s", "september", "thesis", "trans",
    "translated", "unpublished", "version", "vol", "vols",
}


def words(text):
    text = bibber.unicodedata.normalize("NFC", text).lower()
    return set(re.findall(r"[^\W_]+", text))


def main():
    ap = argparse.ArgumentParser(description=__doc__.split("\n", 1)[0])
    ap.add_argument("bib", nargs="*")
    ap.add_argument("--style", choices=bibber_csl.STYLES, default="chicago")
    ap.add_argument("--all", action="store_true")
    args = ap.parse_args()
    bibber.load_bibtex(args.bib or [bibber.default_bib_file()])
    found = [(k, e) for k, e in bibber.bib_data.items()
             if e["entrytype"].lower() not in bibber._CSL_UNSUPPORTED]
    records = {k: bibber._csl_record(k, e) for k, e in found}
    added = collections.defaultdict(list)
    for key, ref in bibber_csl.render(records, args.style).items():
        entry = bibber.bib_data[key]
        parent = (bibber._find_entry(entry.get("crossref", "").strip("{} ")) or (None, {}))[1]
        source = " ".join(bibber.safe_latex_to_text(str(v)) + " " + str(v)
                          for e in (entry, parent) for v in e.values())
        for word in words(ref) - words(source):
            added[word].append(key)
    if not args.all:
        added = {w: k for w, k in added.items() if w not in FORM and not w[0].isdigit()}
    for word, keys in sorted(added.items(), key=lambda kv: -len(kv[1])):
        print(f"{len(keys):5d}  {word:20s} {', '.join(keys[:3])}")
    return 1 if added and not args.all else 0


if __name__ == "__main__":
    sys.exit(main())
