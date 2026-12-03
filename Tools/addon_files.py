"""Which files make up the addon. Shared by deploy.py and release.py.

The lists are allow-lists: a file is shipped only if it sits in one of
the folders named here. Anything else in the repo (.git, .claude,
Tools, notes in the root, package.json, dist/) stays out without
needing to be named.
"""
import pathlib
import re

ROOT = pathlib.Path(__file__).resolve().parent.parent
ADDON = "AzerothAtlas"

# What the game loads: the .toc, the key bindings, and every folder the
# .toc's load list reaches.
GAME_ROOT_FILES = ["AzerothAtlas.toc", "Bindings.xml"]
GAME_DIRS = ["Core", "Compat", "Locales", "Util", "UI", "Map", "Quest",
             "Settings", "Libs", "Gfx", "Snd"]

# Shipped in the release zip but not needed in the game folder.
RELEASE_ONLY_DIRS = ["Docs", "Screenshots"]

# Companion addons shipped beside the main one, each as its own folder
# (Companion/<name> in the repo). The Collector records the quest data
# (Azeroth Atlas only reads it), so deploy installs it even where it
# isn't yet; the others are only updated where already installed.
COMPANIONS = ["AzerothAtlas_Collector", "AzerothAtlas_Export"]
ALWAYS_INSTALL = {"AzerothAtlas_Collector"}

SKIP_NAMES = {".DS_Store", "Thumbs.db", "desktop.ini", "__pycache__", ".git", ".claude"}
SKIP_SUFFIXES = (".swp", ".pyc", ".tmp", ".bak")


def _walk(base, rel_dir):
    """Every file under base/rel_dir as a posix path relative to base."""
    out = []
    start = base / rel_dir
    if not start.is_dir():
        raise SystemExit(f"missing folder: {start}")
    for p in sorted(start.rglob("*")):
        rel = p.relative_to(base)
        if any(part in SKIP_NAMES for part in rel.parts):
            continue
        if p.is_file() and not p.name.endswith(SKIP_SUFFIXES):
            out.append(rel.as_posix())
    return out


def game_files():
    """Files the game needs, relative to the addon root."""
    files = []
    for f in GAME_ROOT_FILES:
        if not (ROOT / f).is_file():
            raise SystemExit(f"missing file: {ROOT / f}")
        files.append(f)
    for d in GAME_DIRS:
        files += _walk(ROOT, d)
    return files


def release_files():
    """Game files plus docs and screenshots."""
    files = game_files()
    for d in RELEASE_ONLY_DIRS:
        files += _walk(ROOT, d)
    return files


def companion_dir(name):
    return ROOT / "Companion" / name


def companion_files(name):
    return _walk(companion_dir(name), ".")


def toc_field(toc_path, field):
    for line in pathlib.Path(toc_path).read_text(encoding="utf-8-sig").splitlines():
        m = re.match(r"##\s*" + re.escape(field) + r"\s*:\s*(.+)", line)
        if m:
            return m.group(1).strip()
    return None


_XML_REF = re.compile(r"<(?:Script|Include)\s+file\s*=\s*\"([^\"]+)\"", re.I)
_XML_COMMENT = re.compile(r"<!--.*?-->", re.S)


def quest_db_problem():
    """None when Quest/Data is what Tools/quest_db/build.py makes from its
    inputs (seed, fixes, recordings), else what's wrong. Deploy and release
    refuse to ship a stale or hand-edited quest database."""
    import subprocess, sys
    r = subprocess.run([sys.executable, str(ROOT / "Tools" / "quest_db" / "build.py"), "--check"],
                       cwd=ROOT, capture_output=True, text=True)
    if r.returncode == 0:
        return None
    return (r.stdout + r.stderr).strip() or "build.py --check failed"


def missing_from_load_list(base, toc_name, files):
    """Files the .toc and its .xml lists load that aren't in `files`.

    Paths are compared without case, as the game does on Windows.
    Returns a list of "path (listed in X)" strings; empty means all good.
    """
    have = {f.lower() for f in files}
    missing = []
    seen = set()

    def check(rel, listed_in):
        key = rel.lower()
        if key not in have:
            missing.append(f"{rel} (listed in {listed_in})")
            return
        if key in seen or not key.endswith(".xml"):
            return
        seen.add(key)
        text = _XML_COMMENT.sub("", (base / rel).read_text(encoding="utf-8-sig", errors="replace"))
        folder = pathlib.PurePosixPath(rel).parent
        for ref in _XML_REF.findall(text):
            check((folder / ref.replace("\\", "/")).as_posix(), rel)

    for line in (base / toc_name).read_text(encoding="utf-8-sig").splitlines():
        line = line.strip()
        if line and not line.startswith("#"):
            check(line.replace("\\", "/"), toc_name)
    return missing
