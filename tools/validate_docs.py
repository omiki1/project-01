#!/usr/bin/env python3
"""Project-01 v3.6 Document Governance & Link Validator."""
import os
import re
import struct
import sys
from pathlib import Path

try:
    import yaml
except ImportError:
    print("ERROR: PyYAML is not installed. Run: pip install pyyaml==6.0.2", file=sys.stderr)
    sys.exit(1)

ROOT = Path(__file__).resolve().parent.parent
CATALOG_PATH = ROOT / "project-docs/_meta/doc-catalog.yaml"

# RULE A/A2 (index exemption): iteration files whose names mark them as
# implementation plans / acceptance records are not required in the catalog.
RULE_A_RE = re.compile(
    r"实施清单|实施计划|详细实施计划|[Pp]lan|roadmap|落地清单|acceptance|验收",
    re.IGNORECASE,
)


def _warn_protocol_version_mismatch(catalog_version) -> None:
    """WARN (never fail) when the catalog protocol_version differs from the
    global governance protocol file, when that file is readable."""
    candidates: list[Path] = []
    sentra_home = os.environ.get("SENTRA_HOME")
    if sentra_home:
        env_path = Path(sentra_home).expanduser()
        candidates.append(
            env_path if env_path.suffix == ".md" else env_path / "document-governance-protocol.md"
        )
    candidates.append(Path.home() / ".sentra" / "document-governance-protocol.md")
    for cand in candidates:
        if not cand.is_file():
            continue
        try:
            head = cand.read_text(encoding="utf-8", errors="ignore")[:8192]
        except OSError:
            return
        m = re.search(r"\d{4}-\d{2}-\d{2}-v[\d.]+", head)
        if m and catalog_version and m.group(0) != str(catalog_version):
            print(
                f"WARN: catalog protocol_version={catalog_version} differs from "
                f"global protocol {m.group(0)} ({cand})"
            )
        return


def _warn_credits_coverage() -> None:
    """WARN (never fail) when shipped BGM / map files are not named in CREDITS.md.

    BGM attribution is currently known-missing, so this stays WARN-only and
    never affects the exit code.
    """
    credits_path = ROOT / "game/assets/CREDITS.md"
    if not credits_path.is_file():
        print("WARN: game/assets/CREDITS.md missing, skipping coverage check")
        return
    try:
        text = credits_path.read_text(encoding="utf-8", errors="ignore")
    except OSError:
        print("WARN: could not read game/assets/CREDITS.md, skipping coverage check")
        return
    bgm_dir = ROOT / "game/assets/audio/bgm"
    if bgm_dir.is_dir():
        for f in sorted(bgm_dir.glob("*.ogg")):
            if f.name not in text:
                print(
                    f"WARN: CREDITS.md does not mention BGM file {f.name} "
                    f"({f.relative_to(ROOT).as_posix()})"
                )
    maps_dir = ROOT / "game/assets/maps"
    if maps_dir.is_dir():
        for f in sorted(maps_dir.rglob("*.png")):
            if f.name not in text:
                print(
                    f"WARN: CREDITS.md does not mention map texture {f.name} "
                    f"({f.relative_to(ROOT).as_posix()})"
                )


def _warn_import_budget() -> None:
    """WARN (never fail) for uncompressed large PNGs.

    Flags PNGs over 4MP whose sibling .png.import keeps compress/mode=0.
    Dimensions come from the 24-byte PNG IHDR header (big-endian).
    """
    assets_dir = ROOT / "game/assets"
    if not assets_dir.is_dir():
        return
    for imp in sorted(assets_dir.rglob("*.png.import")):
        try:
            content = imp.read_text(encoding="utf-8", errors="ignore")
        except OSError:
            continue
        m = re.search(r"compress/mode\s*=\s*(-?\d+)", content)
        if not m or m.group(1) != "0":
            continue
        png = imp.parent / imp.name[: -len(".import")]
        if not png.is_file():
            continue
        try:
            with png.open("rb") as fh:
                header = fh.read(24)
        except OSError:
            continue
        if len(header) < 24 or header[:8] != b"\x89PNG\r\n\x1a\n":
            continue
        width = struct.unpack(">I", header[16:20])[0]
        height = struct.unpack(">I", header[20:24])[0]
        pixels = width * height
        if pixels > 4_000_000:
            print(
                f"WARN: large uncompressed texture {png.relative_to(ROOT).as_posix()} "
                f"is {width}x{height} ({pixels} px, >4MP) with compress/mode=0 "
                f"({imp.relative_to(ROOT).as_posix()})"
            )


def main() -> int:
    if not CATALOG_PATH.is_file():
        print("DOC_VALIDATION: FAIL")
        print(f" - Missing catalog file: {CATALOG_PATH.relative_to(ROOT).as_posix()}")
        return 1
    try:
        data = yaml.safe_load(CATALOG_PATH.read_text(encoding="utf-8"))
    except yaml.YAMLError as exc:
        print("DOC_VALIDATION: FAIL")
        print(f" - Invalid YAML in doc-catalog.yaml: {exc}")
        return 1
    if not isinstance(data, dict) or "status_enum" not in data or "documents" not in data:
        print("DOC_VALIDATION: FAIL")
        print(" - doc-catalog.yaml missing required top-level keys: status_enum, documents")
        return 1
    _warn_protocol_version_mismatch(data.get("protocol_version"))
    _warn_credits_coverage()
    _warn_import_budget()
    valid_status = set(data.get("status_enum") or [])
    docs = data.get("documents") or []

    errors: list[str] = []
    seen_ids: set[str] = set()
    indexed_paths: set[str] = set()

    for d in docs:
        doc_id = d.get("id")
        if not doc_id:
            errors.append("Catalog document missing 'id'")
            continue
        if doc_id in seen_ids:
            errors.append(f"Duplicate id: {doc_id}")
        seen_ids.add(doc_id)
        status = d.get("status")
        if status not in valid_status:
            errors.append(f"Invalid status for {doc_id}: {status}")
        doc_path = d.get("path")
        if not doc_path:
            errors.append(f"Catalog document {doc_id} missing 'path'")
            continue
        p = ROOT / doc_path
        if not p.exists():
            errors.append(f"Missing catalog file: {doc_path}")
        rel = doc_path.replace("\\", "/")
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
    for base in (ROOT / "AGENT.md", ROOT / "README.md", ROOT / "CLAUDE.md", ROOT / "game/assets/CREDITS.md"):
        if base.exists():
            all_md.append(base)
    rules_dir = ROOT / ".claude" / "rules"
    if rules_dir.is_dir():
        all_md.extend(sorted(rules_dir.glob("*.md")))
    for p in sorted((ROOT / "project-docs").rglob("*.md")):
        all_md.append(p)
        rel = p.relative_to(ROOT).as_posix()
        if p.name == "README.md":
            continue
        if rel.startswith("project-docs/iterations/") and RULE_A_RE.search(p.name):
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
