#!/usr/bin/env python3
"""Checks every skill against the repo's mechanical rules. Run before committing: python3 scripts/check.py"""

import re
import sys
from pathlib import Path

REPO = Path(__file__).resolve().parent.parent
MAX_LINES = 500
KEBAB = re.compile(r"^[a-z0-9]+(-[a-z0-9]+)*$")
PRIVATE = [
    (re.compile(r"/Users/[^/\s]+|/home/[^/\s]+|[A-Z]:\\Users\\"), "本地绝对路径"),
    (re.compile(r"\b(?!git@)[\w.+-]+@(?:[\w-]+\.)+[a-z]{2,}\b"), "邮箱"),
    (re.compile(r"\b(sk-[A-Za-z0-9_-]{20,}|ghp_[A-Za-z0-9]{20,}|github_pat_\w{20,}|AKIA[0-9A-Z]{16}|xox[bp]-[\w-]{10,})"), "token 或 API key"),
]

errors: list[str] = []


def err(path: Path, msg: str) -> None:
    errors.append(f"{path.relative_to(REPO)}: {msg}")


def frontmatter(text: str) -> dict[str, str] | None:
    m = re.match(r"^---\n(.*?)\n---\n", text, re.S)
    if not m:
        return None
    keys: dict[str, str] = {}
    for line in m.group(1).splitlines():
        k, sep, v = line.partition(":")
        if sep and not line.startswith((" ", "\t")):
            keys[k.strip()] = v.strip()
    return keys


skills = sorted(
    p.parent for p in (REPO / "skills").glob("*/*/SKILL.md") if "deprecated" not in p.parts
)
readme = (REPO / "README.md").read_text(encoding="utf-8")

for d in skills:
    rel = d.relative_to(REPO).as_posix()
    md = d / "SKILL.md"
    text = md.read_text(encoding="utf-8")
    fm = frontmatter(text)
    if fm is None:
        err(md, "缺 frontmatter")
    else:
        if set(fm) != {"name", "description"}:
            err(md, f"frontmatter 只能有 name 和 description，现在是 {sorted(fm)}")
        if fm.get("name") != d.name or not KEBAB.match(d.name):
            err(md, f"name 要和目录名一致且是 kebab-case（目录 {d.name}，name {fm.get('name')}）")
        if not fm.get("description"):
            err(md, "description 是空的")
    if text.count("\n") > MAX_LINES:
        err(md, f"超过 {MAX_LINES} 行，拆到 references/")
    for link in re.findall(r"\]\(([^)#\s]+)\)", text):
        if not re.match(r"[a-z]+:", link) and not (d / link).resolve().exists():
            err(md, f"链接指向不存在的文件：{link}")
    refs_dir = d / "references"
    if refs_dir.is_dir():
        for ref_md in sorted(refs_dir.rglob("*.md")):
            ref_text = ref_md.read_text(encoding="utf-8")
            if ref_text.count("\n") > MAX_LINES:
                err(ref_md, f"超过 {MAX_LINES} 行，需精简或拆分")
            for link in re.findall(r"\]\(([^)#\s]+)\)", ref_text):
                if not re.match(r"[a-z]+:", link) and not (ref_md.parent / link).resolve().exists():
                    err(ref_md, f"链接指向不存在的文件：{link}")
    yaml = d / "agents/openai.yaml"
    if not yaml.exists():
        err(d, "缺 agents/openai.yaml")
    else:
        y = yaml.read_text(encoding="utf-8")
        for key in ("interface:", "display_name:", "short_description:"):
            if key not in y:
                err(yaml, f"缺 {key.rstrip(':')}")
    if f"](./{rel})" not in readme:
        err(d, f"README.md 里没有指向 ./{rel} 的一行")

for f in sorted(REPO.rglob("*")):
    if not f.is_file() or ".git" in f.parts or f.suffix not in {".md", ".yaml", ".yml", ".json", ".sh", ".py", ".ps1"}:
        continue
    if f == Path(__file__).resolve():
        continue
    for n, line in enumerate(f.read_text(encoding="utf-8", errors="ignore").splitlines(), 1):
        for pat, what in PRIVATE:
            if pat.search(line):
                err(f, f"第 {n} 行像是{what}")

if errors:
    print("\n".join(errors))
    sys.exit(1)
print(f"ok：{len(skills)} 个 skill")
