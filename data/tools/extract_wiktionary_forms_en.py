#!/usr/bin/env python3
"""Extract English inflected forms from the Wiktionary data published by kaikki.org.

Only lemmas that are headwords of the dictionary are exported. Archaic, dialectal
and similar forms ("hath", "doth") and other spellings of a lemma ("to-day") are
for readers of old books. They are kept only where the dictionary has no such
word and no usual form explains it. They begin with "~", because they are of use
only when nothing else is found: "de" is "the" too.

Usage:
    curl -LO https://kaikki.org/dictionary/English/kaikki.org-dictionary-English.jsonl.gz
    data/tools/extract_wiktionary_forms_en.py kaikki.org-dictionary-English.jsonl.gz \
        data/en-cs/en-cs.txt data/en-forms/wiktionary/forms.tsv
"""

from __future__ import annotations

import argparse
import gzip
import json
import re
from collections import defaultdict
from pathlib import Path

INFLECTION_TAGS = {
    "plural", "past", "participle", "gerund", "third-person", "second-person", "first-person",
    "comparative", "superlative",
}
DERIVATION_TAGS = {
    "table-tags", "inflection-template", "canonical", "romanization", "abbreviation", "contraction",
    "error-unrecognized-form", "error-unknown-tag", "misspelling", "positive", "adverb", "adjective",
    "noun-from-verb", "initialism", "acronym", "clipping", "possessive", "diminutive",
}
UNUSUAL_TAGS = {
    "archaic", "obsolete", "dated", "dialectal", "nonstandard", "humorous", "pronunciation-spelling",
    "rare", "alternative", "eye-dialect", "informal", "slang", "colloquial", "proscribed", "poetic",
    "Early-Modern", "historical", "uncommon", "childish", "Internet", "Scotland", "Ireland",
    "Northern-England", "Northumbria", "East-Anglia", "Southern-US", "Appalachia",
    "African-American-Vernacular", "Geordie", "Yorkshire", "Multicultural-London",
}
UNUSUAL_MARK = "~"
WORD_RE = re.compile(r"[^\W\d_]+(?:['-][^\W\d_]+)*")


def dictionary_headwords(en_cs: Path) -> set[str]:
    with en_cs.open(encoding="utf-8") as source:
        rows = (line.rstrip("\n").split("\t") for line in source if not line.startswith("#"))
        words = {columns[0] for columns in rows if len(columns) == 5 and columns[1] and is_word(columns[0])}
    return {word.lower() for word in words} | {word for word in words if is_acronym(word)}


def normalize(text: str) -> str:
    # "Mrs" would be the plural of "Mr" otherwise, because "MRs" is the one of "MR"
    return text if is_acronym(text) else text.lower().replace("’", "'").strip("'")


def is_word(text: str) -> bool:
    return WORD_RE.fullmatch(text) is not None


def is_acronym(text: str) -> bool:
    return len(text) > 1 and text.isupper()


def entries(kaikki: Path):
    opener = gzip.open if kaikki.suffix == ".gz" else open
    with opener(kaikki, "rt", encoding="utf-8") as source:
        for line in source:
            entry = json.loads(line)
            # names are spelled like common words: "Mays" is the plural of "May"
            if entry.get("lang_code") == "en" and entry.get("pos") not in ("name", "symbol", "character"):
                yield entry


def spelling_targets(entry: dict) -> set[str]:
    senses = [s for s in entry.get("senses") or () if not s.get("form_of")]
    if not senses or not all(s.get("alt_of") for s in senses):
        return set()
    return {
        normalize(target.get("word", ""))
        for s in senses
        if not set(s.get("tags") or ()) & DERIVATION_TAGS
        for target in s["alt_of"]
    }


def extract(kaikki: Path, headwords: set[str]) -> dict[str, set[str]]:
    lemmas_of: dict[str, set[str]] = defaultdict(set)
    unusual: dict[str, set[str]] = defaultdict(set)
    spellings: dict[str, set[str]] = defaultdict(set)
    thou_forms: set[tuple[str, str]] = set()
    other_forms: set[tuple[str, str]] = set()

    def add(form: str, lemmas: set[str], tags: set[str]) -> None:
        # "'s" and "'re" are no words
        clitic = form[:1] in ("'", "’") and len(form) < 4
        form = normalize(form)
        if is_word(form) and not clitic and not tags & DERIVATION_TAGS:
            (unusual if tags & UNUSUAL_TAGS else lemmas_of)[form].update(lemmas - {form})

    for entry in entries(kaikki):
        word = normalize(entry.get("word", ""))
        senses = entry.get("senses") or ()
        for sense in senses:
            tags = set(sense.get("tags") or ())
            if not sense.get("form_of") or not tags & INFLECTION_TAGS:
                continue
            # Further targets are pieces of the explanation.
            lemma = normalize(sense["form_of"][0].get("word", ""))
            if lemma in headwords:
                add(word, {lemma}, tags)
                (thou_forms if {"archaic", "second-person"} <= tags else other_forms).add((word, lemma))

        # The verb "doe" is an old spelling of "do", although "doe" is a headword too.
        targets = spelling_targets(entry) & headwords
        if targets:
            spellings[word] |= targets
        elif word not in headwords:
            continue
        lemmas = targets or {word}
        word_tags = set(senses[0].get("tags") or ()) & UNUSUAL_TAGS if senses else set()
        for form in entry.get("forms") or ():
            tags = set(form.get("tags") or ())
            if tags & INFLECTION_TAGS:
                # The table of "it" has "they", but genuine irregulars like "went" have their own entries.
                if entry["pos"] != "pron" and "suppletive" not in tags:
                    add(form.get("form", ""), lemmas, tags | word_tags)
            elif "alternative" in tags and not tags & DERIVATION_TAGS:
                spellings[normalize(form.get("form", ""))] |= lemmas

    # The table of "be" does not say that "art" is archaic.
    for form, lemma in thou_forms - other_forms:
        lemmas_of[form].discard(lemma)
    for source in (unusual, spellings):
        for form, lemmas in source.items():
            marked = UNUSUAL_MARK + form
            if form not in headwords and is_word(form) and not lemmas_of.get(form) and not lemmas_of.get(marked):
                lemmas_of[marked] = lemmas

    forms_of: dict[str, set[str]] = defaultdict(set)
    for form, lemmas in lemmas_of.items():
        word = form.removeprefix(UNUSUAL_MARK).lower()
        for lemma in map(str.lower, lemmas):
            # nobody looking up "as" or "is" means the plural of a letter
            if min(len(word), len(lemma)) > 1 and word != lemma:
                forms_of[lemma].add(form.lower())
    return forms_of


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("kaikki", type=Path)
    parser.add_argument("en_cs", type=Path)
    parser.add_argument("output", type=Path)
    args = parser.parse_args()

    forms_of = extract(args.kaikki, dictionary_headwords(args.en_cs))
    args.output.parent.mkdir(parents=True, exist_ok=True)
    with args.output.open("w", encoding="utf-8") as out:
        out.write(
            "# English inflected forms extracted from Wiktionary (https://en.wiktionary.org)\n"
            "# via wiktextract / kaikki.org by data/tools/extract_wiktionary_forms_en.py.\n"
            "# License: CC BY-SA 4.0 (Wiktionary contributors).\n"
            "# Format: lemma<TAB>form|form|... An archaic, dialectal or otherwise unusual form begins with \"~\".\n"
        )
        for lemma in sorted(forms_of):
            out.write(f"{lemma}\t{'|'.join(sorted(forms_of[lemma]))}\n")
    print(f"{len(forms_of)} lemmas, {sum(map(len, forms_of.values()))} forms -> {args.output}")


if __name__ == "__main__":
    main()
