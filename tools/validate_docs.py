#!/usr/bin/env python3
"""Project-01 v3.6 Document Governance & Link Validator."""
import re
import sys
from pathlib import Path
import yaml

ROOT = Path(__file__).resolve().parent.parent
CATALOG_PATH = ROOT / "project-docs/_meta/doc-catalog.yaml"


def main() -> int:
    data = yaml.safe_load(CATALOG_PATH.read_text(encoding="utf-8"))
    valid_status = set(data["status_enum"])
    docs = data["documents"]

    errors: list[str] = []
    seen_ids: set[str] = set()
    indexed_paths: set[str] = set()

    for d in docs:
        if d["id"] in seen_ids:
            errors.append(f"Duplicate id: {d['id']}")
        seen_ids.add(d["id"])
        if d["status"] not in valid_status:
            errors.append(f"Invalid status for {d['id']}: {d['status']}")
        p = ROOT / d["path"]
        if not p.exists():
            errors.append(f"Missing catalog file: {d['path']}")
        rel = d["path"].replace("\\", "/")
        indexed_paths.add(rel)

        fname = Path(rel).name
        if rel.startswith("project-docs/product/"):
            if re.match(r"^\d{4}-\d{2}-\d{2}-", fname):
                errors.append(f"L0 product file must not have date prefix: {rel}")
        elif rel.startswith((
            "project-docs/domain/",
            "project-docs/decisions/",
            "project-docs/fix-issue/",
            "project-docs/learnings/",
            "project-docs/deploy/",
            "project-docs/reports/",
            "project-docs/handoff/",
            "project-docs/iterations/",
        )):
            if not re.match(r"^\d{4}-\d{2}-\d{2}-", fname):
                errors.append(f"Missing YYYY-MM-DD- prefix: {rel}")

    all_md: list[Path] = []
    for base in (ROOT / "AGENT.md", ROOT / "README.md", ROOT / "game/assets/CREDITS.md"):
        if base.exists():
            all_md.append(base)
    for p in sorted((ROOT / "project-docs").rglob("*.md")):
        all_md.append(p)
        rel = p.relative_to(ROOT).as_posix()
        if p.name == "README.md":
            continue
        if rel.startswith("project-docs/iterations/") and ("实施计划" in p.name or "验收" in p.name):
            continue
        if rel not in indexed_paths:
            errors.append(f"Unindexed doc: {rel}")

    link_re = re.compile(r"\[[^\]]*\]\(([^)]+)\)")
    rel_link_count = 0
    web_link_count = 0
    for md in all_md:
        text = md.read_text(encoding="utf-8")
        text_no_code = re.sub(r"```[\s\S]*?```", "", text)
        for m in link_re.finditer(text_no_code):
            raw = m.group(1).strip()
            if raw.startswith(("http://", "https://")):
                web_link_count += 1
                continue
            if raw.startswith(("mailto:", "#")):
                continue
            target = raw.split("#")[0]
            if not target:
                continue
            rel_link_count += 1
            resolved = (md.parent / target).resolve()
            if not resolved.exists():
                errors.append(f"Broken link in {md.relative_to(ROOT).as_posix()}: {raw}")

    if errors:
        print("DOC_VALIDATION: FAIL")
        for err in errors:
            print(" -", err)
        return 1

    print(
        f"DOC_VALIDATION: PASS (catalog={len(docs)}, markdown_files={len(all_md)}, "
        f"relative_links={rel_link_count}, web_links={web_link_count})"
    )
    return 0


if __name__ == "__main__":
    sys.exit(main())
