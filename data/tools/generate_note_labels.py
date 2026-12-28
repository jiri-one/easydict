#!/usr/bin/env python3
"""Shared labels keep the website, the app and its Android API from drifting."""

import json
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]


def literal(text: str) -> str:
    """The same in Dart and Kotlin."""
    return json.dumps(text, ensure_ascii=False).replace("$", r"\$")


def main():
    labels = json.loads((ROOT / "web/web/note_labels.json").read_text(encoding="utf-8"))
    entries = "\n".join(
        f"  {literal(code)}: ({literal(cs)}, {literal(en)}),"
        for code, (cs, en) in labels.items()
    )
    kotlin = "\n".join(
        f"    {literal(code)} to ({literal(cs)} to {literal(en)}),"
        for code, (cs, en) in labels.items()
    )
    (ROOT / "app/lib/data/note_labels.g.dart").write_text(
        "// Generated from web/web/note_labels.json to keep both interfaces in sync.\n"
        "part of 'notes.dart';\n\n"
        f"const _explanations = <String, (String, String)>{{\n{entries}\n}};\n",
        encoding="utf-8",
    )
    (ROOT / "app/android/app/src/main/kotlin/one/jiri/easydict/api/NoteLabels.kt").write_text(
        "// Generated from web/web/note_labels.json to keep all interfaces in sync.\n"
        "package one.jiri.easydict.api\n\n"
        f"internal val NOTE_LABELS: Map<String, Pair<String, String>> = mapOf(\n{kotlin}\n)\n",
        encoding="utf-8",
    )


if __name__ == "__main__":
    main()
