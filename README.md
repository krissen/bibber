# bibber

APA 7 references from biblatex/BibTeX files, in Swedish or English. You can
look entries up by citation key, take the best fuzzy-search match, or browse an
interactive search with clipboard copy.

```console
$ bibber --lang en -k Skollag2010
SFS 2010:800. *Skollag* [amended up to and including SFS 2026:1636]. https://www.riksdagen.se/…
```

Output is Markdown: italics are written as `*…*`.

## Install

```bash
git clone https://github.com/krissen/bibber.git
cd bibber
python3 -m venv .venv
.venv/bin/pip install -e .
ln -s "$PWD/.venv/bin/bibber" ~/bin/bibber   # or any directory on $PATH
```

bibber depends on `bibtexparser` 2 (currently a pre-release), `pylatexenc`,
`fuzzywuzzy` with `python-Levenshtein`, and `prompt_toolkit` and `pyperclip`
for the interactive mode. `--style chicago` also needs `pandoc`.

## Usage

```bash
bibber -k KEY [KEY …]           # one reference per paragraph, in the order given
bibber -k A -k B                # -k can be repeated
bibber --keys keys.txt          # one key per line; '#' comments; '-' reads stdin
bibber -1 search terms          # best match
bibber -n 5 search terms        # five best matches
bibber -q A -q B                # several searches, one APA-sorted list
bibber "A | B"                  # the same, the searches separated by |
bibber -q A -q B --key-only     # the citekeys instead, one per line
bibber -q A -q B -i             # ask about every search, even certain ones
bibber -q A -q B --no-interactive   # skip uncertain searches instead of asking
bibber search terms             # interactive search (TUI)
bibber -f bib -k KEY            # the BibTeX entry instead of APA
bibber --style chicago --keys keys.txt   # Chicago author-date list (needs pandoc)
bibber --open -k KEY            # open the file linked to the entry
bibber -V                       # version (-v is --verbose)
bibber --lang sv -k KEY         # language for this run only
bibber --lang en -k KEY --no-translation   # original titles only
bibber --lang en -k A B --no-translation-for A   # …for one entry
bibber -b local.bib -b main.bib -k KEY   # several files; the first one wins on duplicate keys
```

### Default file

Without `-b`, bibber reads the file named by `$BIBBER_BIB`. If that is unset,
it uses the first non-comment line of `~/.config/bibber/default_bib`
(`$XDG_CONFIG_HOME` is respected). If neither exists, it falls back to the last
file you loaded.

```bash
mkdir -p ~/.config/bibber
echo "~/path/to/library.bib" > ~/.config/bibber/default_bib
```

### Language

The interactive command `lang sv|en` sets the language and saves it in
`lang.json` in the cache directory (see Cache below). The saved language is the
default for every later run, not only the current session. `--lang` overrides
it for one run and saves nothing.

### Several searches

`-q QUERY` can be repeated, and one query may hold several searches separated by `|`, quoted so the shell does not read it as a pipe: `bibber "A | B"` is `bibber -q A -q B`. `-q` always prints a list, also with one `-q`, so a script that builds the arguments from a list gets the same kind of output for one item as for several. Each search picks its best hit, and the list is sorted as an APA 7 reference list (author, year, title); `-k` keeps its given order (suffix letters follow the `--lang` collation). Two searches that pick the same entry print it once, and works by the same author in the same year get the usual suffixes (`2004a`, `2004b`).

A pick is uncertain when the best hit does not match every search term exactly, or when the runner-up scores as high. On a terminal an uncertain search is resolved interactively: the candidates are shown with their keys, and you choose one or skip. `-i` asks about every search, also the certain ones; `--no-interactive` never asks. Without interaction (no terminal, or `--no-interactive`) an uncertain search is skipped with a warning on stderr that names the search and the candidates' keys, and the exit code is 1. Both flags need `-q` or `|`, and `-1`/`-n` cannot be combined with them.

`--key-only` prints the citation keys instead of the references, one per line, for `-1`, `-n` and several searches, so the output can be read back:

```bash
bibber -q A -q B --key-only | bibber --keys -
```

The compact `sc` view of the interactive mode also shows the key.

In the interactive mode, `nyckel <index>` (Swedish) or `key <index>` (English) copies the citekey of the hit at `<index>` in the last list shown, next to `kopiera`/`copy`, which copies the formatted reference; in the list view (TUI) that `sök`/`search` opens when more than five hits match perfectly, `k` copies the citekey of the selected hit and Enter still copies the reference, except while the `/` filter is active, where `k` is filter text. The confirmation says whether a reference or a key was copied.

### Opening the linked file

`bibber --open -k KEY` opens the file in the entry's `file` field, usually a PDF, in the system's default application (`open` on macOS, `xdg-open` on Linux) and prints its path. In the interactive mode, `öppna <index>` or `open <index>` opens the file of a hit in the last list shown, and `o` does the same for the selected hit in the list view.

The field can hold a plain path or the JabRef form `description:path:type`. A relative path starts from the directory of the `.bib` file the entry came from; if that file is a symlink, the directory of its target is tried too. With several files, bibber opens the first one that exists and lists the others. An entry without a file of its own opens the file of its `crossref` parent, such as the journal issue an article appeared in, and the message says so. If there is no file to open, bibber says why, and `--open` exits with code 1.

### Styles

`--style apa` is the default. `--style chicago` prints Chicago author-date (18th edition) and needs [pandoc](https://pandoc.org) on `$PATH` (tested with 3.15). The references are always in English; `--lang` only affects bibber's messages. bibber looks up the entries, resolves crossrefs and corrects the fields, and pandoc formats them with the CSL file in `bibber_csl/`. A list from `-k`, `--keys` or `-q` comes in the style's own order, since the year suffixes follow it.

- **Chapter pages** are printed, which the official 18th edition CSL file does not do: `edited by X, 159–76. Publisher.` Place of publication is left out.
- **Titles** without a `langid`, or with an English one, get headline capitals. Titles in other languages keep the casing in the data, so set `langid` on them. For a chapter in a book in another language, set it on both. A journal name keeps the capitals it has. bibber names the entries that lack it on stderr.
- **Missing data** is never filled in. A chapter without `pages` is printed without them and named on stderr.
- **Theses** are printed as `PhD thesis, <department>, <university>`, without `series` and `number`.
- **Refused entry types.** `@legislation` and `@periodical` stop the run with exit code 1, because the CSL style gives them a wrong form (it cites every statute as a US public law).

A new style is a CSL file in `bibber_csl/` and one line in its `STYLES`.

### Lint

`--lint` reads the same `.bib` sources as a normal run but prints warnings about
names that are probably wrong instead of references. One line per finding:
citation key, field, the name as written, a rule id, a short explanation and a
suggested form when it is unambiguous. The exit code is 0 when the library is
clean, 1 when there are findings, and 2 when no data could be loaded; `R3` is
informational and does not affect the exit code.

- `R1` a possible organization name written as a person (`Advance HE`); brace
  it (`{{Advance HE}}`). The word list is bibber's own heuristic, not a standard.
- `R2` the surname is a lone initial and the name has no comma
  (`Coburn C. E.`).
- `R3` a suffix was rescued from a position BibTeX does not use
  (`Harrell, Frank E, Jr.`); informational.
- `R5` a lowercase particle ends the given name (`Brömssen, Kerstin von`).
- `R6` more top-level commas than a name has, beyond the suffix pattern
  (`Govinda, R., Singh, Abhimanyu`).
- `R7` the given name ends with a hyphen (`xu, Shi-`).
- `R8` a particle is glued to the surname, or the surname is
  mis-capitalized (`vanAntwrpen`).

The rules only warn; they never change the entry. Fix the data in the library.

## What is rendered

bibber covers the entry types that come up in Swedish humanities and education
research:

- articles
- books, edited volumes, proceedings, reference works, manuals and booklets
- chapters, with crossref inheritance
- theses, including licentiate theses
- reports
- conference papers
- whole journal issues (`@periodical`)
- unpublished works
- software and data sets
- web pages and miscellaneous entries
- Swedish and US statutes (`@legislation`; a US statute has its code in `location`)

A few rules that go beyond the obvious:

- **Titles.** `title` and `subtitle` are joined with a colon, and the first
  letter after the colon is capitalised. A word in braces keeps its case, so
  `{shiny}` stays lowercase. `titleaddon` follows the title as a bracketed
  description.
- **No author.** Without an author or editor, the title moves into the author
  position and the date follows it: `*Bibel 2000*. (2000). Verbum.` The title
  keeps its own style, italic for a book or web page and plain for an article or
  chapter. A chapter's `editor` edits the book, so a chapter without an author
  is rendered the same way, with the editor in the "In" part.
- **Reports.** The `type` or `series` and the `number` go in parentheses, as in
  `(Rapport 5786)`, or `(Report No. 5786)` in English. The publisher is left
  out when it is the same as the author.
- **Whole journal issues.** `title` is the journal and `issuetitle` is the title of the issue: `Den aktive eleven [Tidskriftsnummer]. (2023). *Bedre Skole*, *35*(4).` English output has no description of its own. A `titleaddon`, for example `Special issue`, is printed in its place in both languages.
- **Notes.** `note` and `annotate` are never printed, so working notes in the library stay out of the reference list. A description that belongs in the reference goes in `titleaddon`.
- **Unpublished works.** bibber prints `[Unpublished manuscript]` only when the entry says so, in `titleaddon`.
- **Conference papers.** An unpublished paper or a web page (`@unpublished`, `@misc`, `@online`) with an `eventtitle` prints the conference and its `venue` after the title: `*Title* [Konferensbidrag]. NARST annual conference, Philadelphia.` The description comes from `titleaddon`. A paper in published proceedings is an `@inproceedings` and prints the volume instead.
- **Software and data sets.** `version` is printed after the title, and `@software` and `@dataset` get a description: `*AntConc* (Version 4.2.0) [Computer software].` A `titleaddon` replaces the description. A `@manual` prints its version without a description. The first version of a data set is not printed.
- **Record numbers.** A `number` that starts with `Dnr` in a `@misc` or `@online` entry is printed after the title: `*Title* (Dnr 41-2012:2569).`
- **Swedish statutes.** These are rendered as
  `SFS 2010:800. *Skollag* [ändrad t.o.m. SFS …]. URL`, using the fields
  `number`, `series` and `version`.
- **Translators.** `translator` is printed in parentheses after the title, together with the edition: `*Antikens religioner: …* (M. Brogren, övers.; 2 uppl.)`. The editor of a book that also has an author goes in the same place. `origdate` is printed last, as `(Original work published 1930).`
- **Translated titles.** `title_translation_<lang>` holds a translation of the
  whole title, subtitle included. The field name follows biblatex-ms syntax,
  and `<lang>` is `en` or `sv`. When the field matches the output language,
  the translation is printed in brackets after the original title, outside
  the italics:
  `Hylén, T. (2012). Essentialism i religionsundervisningen: … [Essentialism in teaching religion: …].`
  Without a field for the output language, nothing is added. A Swedish
  text, for example, does not translate English titles.
  `--no-translation-for KEY` drops the translation for one entry, which can be
  named by key or by an `ids` alias. The option can be repeated.
  `--no-translation` drops it everywhere. The krissen-tex module
  `krissen_translation` does the same in biblatex-apa.
- **Year suffixes.** When one `-k`/`--keys` call prints several works by the
  same author (or the same group of authors) in the same year, the year gets
  a letter: `(2004a)`, `(2004b)`. Letters follow the APA 7 order (year-only
  works first, then by date, then alphabetically by title), whatever order
  the keys were given in. A single key, works with different authors or
  years, and undated works get no suffix.
- **Aliases.** `-k` also finds an entry by any key listed in its `ids` field,
  as biblatex does.
- **Crossref.** Chapters inherit their volume's fields the way biblatex does,
  and articles inherit their issue's. Fields that identify the parent itself,
  such as its DOI, ISBN or file, are not inherited.

The APA manual has no rules for Swedish public documents. The Swedish forms
follow the APA 7 guides of Lund University Library. They are named in the code
comments next to each rule.

## Version

`bibber --version` prints `0.1.0` on a release, when HEAD carries the tag
`v0.1.0`. On any other commit it prints `0.1.0+abc1234`, the release plus the
short commit. git is asked only in bibber's own source tree, never in the
current directory. An installed copy without `.git` reports its release. A
source tree whose git does not answer reports `0.1.0+unknown`.

## Cache

Parsed files are cached in `~/.cache/bibber/` (`$BIBBER_CACHE_DIR`). The cache
key covers the files, their order and the bibber source, so an edited file or a
new version invalidates the cache.

## Tests

```bash
./bibber_test.sh                 # uses .venv/bin/python; BIBBER_PYTHON overrides
```

The suite is self-contained. It writes its fixtures to a temporary directory
and points `BIBBER_CACHE_DIR` there.

## Related tools

pandoc (`--citeproc`) and Typst render APA 7 from the same `.bib` files and
are the right tools for a whole manuscript. In a side-by-side run neither one
produced the Swedish statute or doctoral-thesis forms, and neither printed
translated titles. Pickers such as fzf-bibtex search a library and output keys.
bibber does a narrower job: a few references, found by key or fuzzy search, as
finished APA text in Swedish or English. See
[docs/comparison.md](docs/comparison.md) for the outputs and for when to use
something else.

## License

Apache License 2.0, see [LICENSE](LICENSE). The CSL file in `bibber_csl/` is a modified copy of the official Chicago style and is licensed under [CC BY-SA 3.0](https://creativecommons.org/licenses/by-sa/3.0/). Its header describes the changes.
