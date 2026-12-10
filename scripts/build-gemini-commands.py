#!/usr/bin/env python3
"""Generate Gemini CLI .toml custom commands from canonical Claude Code commands/*.md."""

import os
import re
import sys
from pathlib import Path


def parse_frontmatter(text: str):
    match = re.match(r"^---\s*\n(.*?)\n---\s*\n(.*)$", text, re.DOTALL)
    if not match:
        return {}, text
    fm_block, body = match.group(1), match.group(2)
    meta = {}
    for line in fm_block.splitlines():
        if ":" in line:
            key, val = line.split(":", 1)
            meta[key.strip()] = val.strip().strip('"').strip("'")
    return meta, body.strip()


def escape_toml_basic_string(s: str) -> str:
    return s.replace("\\", "\\\\").replace('"', '\\"')


def convert_body_for_gemini(body: str) -> str:
    # Replace Claude Code's $ARGUMENTS with Gemini CLI's {{args}}
    body = body.replace("$ARGUMENTS", "{{args}}")
    # Escape backslashes and triple double-quotes for TOML multi-line basic strings
    body = body.replace("\\", "\\\\")
    body = body.replace('"""', '\\"\\"\\"')
    return body


def main():
    repo_root = Path(__file__).resolve().parent.parent
    src_dir = repo_root / "commands"
    out_dir = Path(sys.argv[1]) if len(sys.argv) > 1 else repo_root / "adapters" / "gemini" / "commands"
    out_dir.mkdir(parents=True, exist_ok=True)

    count = 0
    for md_file in sorted(src_dir.glob("career-*.md")):
        raw = md_file.read_text(encoding="utf-8")
        meta, body = parse_frontmatter(raw)
        desc = meta.get("description", f"Career Coach command: /{md_file.stem}")
        gemini_body = convert_body_for_gemini(body)

        toml_content = (
            f'description = "{escape_toml_basic_string(desc)}"\n\n'
            f'prompt = """\n{gemini_body}\n"""\n'
        )
        out_path = out_dir / f"{md_file.stem}.toml"
        out_path.write_text(toml_content, encoding="utf-8")
        count += 1

    print(f"Generated {count} Gemini CLI command files in {out_dir}")


if __name__ == "__main__":
    main()
