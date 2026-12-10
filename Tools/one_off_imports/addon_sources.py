"""Saved copies of the addons the import tools read (2026-12-02).

The tools here used to read whatever addon versions were installed in the
game folder (G:), so a re-run after an addon update changed the data
silently (QuestieDB 1.1.9 did, in Hyjal). Now each addon the tools read is
kept as a zip of just the files they open, labelled with its version:

    Tools/one_off_imports/snapshots/addons/<Addon>-<version>.zip

and the tools read those. The zips are unpacked on first use into
snapshots/addons/_unpacked/ (not in git).

    python Tools/one_off_imports/<tool>.py              the saved copies
    python Tools/one_off_imports/<tool>.py --installed  the game folder's, on purpose
    python Tools/one_off_imports/addon_sources.py --list
    python Tools/one_off_imports/addon_sources.py --save QuestieDB
        save the installed QuestieDB as a new copy (its .toc and .lua
        files), and make it the one the tools read (PINNED below)

Which files each tool opens was logged by running it (2026-12-02): rebuilt
from these copies, every quest table comes out byte-identical to the
shipped one.
"""
import os, pathlib, re, shutil, sys, zipfile

HERE = pathlib.Path(__file__).resolve().parent
SNAPSHOTS = HERE / "snapshots" / "addons"
UNPACKED = SNAPSHOTS / "_unpacked"
INSTALLED = pathlib.Path(os.environ.get("AZEROTHATLAS_GAME_ADDONS",
                                        r"G:\World of Warcraft\_forever_\Interface\AddOns"))

# The copy each tool reads unless told otherwise.
PINNED = {
    "QuestieDB": "1.1.9",
    "Questie": "12.17.1",
    "Carbonite": "v12.1.0-00026",
    "Carbonite.Quests": "v12.1.0-00026",
    "ForeverDungeonJournal": "3.0.5",
    "DungeonGuideForever": "0.2.9",
    "GatherMate2_Data": "v42.0",
    "Leatrix_Maps": "1.60.39",
}

# --installed anywhere on a tool's command line: read the game folder. Taken
# off the command line here, before the tool reads its own arguments.
INSTALLED_MODE = "--installed" in sys.argv
if INSTALLED_MODE:
    sys.argv = [a for a in sys.argv if a != "--installed"]


def _unpack(name, version):
    """The folder holding this saved copy, unpacked."""
    z = SNAPSHOTS / ("%s-%s.zip" % (name, version))
    if not z.exists():
        sys.exit("No saved copy of %s %s (%s). Save one with addon_sources.py --save %s."
                 % (name, version, z, name))
    if version == PINNED.get(name):
        out = UNPACKED / "AddOns" / name       # an AddOns-like folder, for tools that take one
    else:
        out = UNPACKED / ("%s-%s" % (name, version))
    stamp = out / ".snapshot"
    want = "%s %d" % (z.name, z.stat().st_size)
    if not (stamp.exists() and stamp.read_text() == want):
        if out.exists():
            shutil.rmtree(out)
        out.mkdir(parents=True)
        with zipfile.ZipFile(z) as f:
            f.extractall(out)
        stamp.write_text(want)
    return out


def folder(name, version=None):
    """An addon's folder: the saved copy (PINNED, or this version), or the
    game folder's with --installed."""
    if INSTALLED_MODE:
        return INSTALLED / name
    return _unpack(name, version or PINNED[name])


def root(*names):
    """An AddOns-like folder holding these addons (default: every pinned
    one), for tools that take the whole AddOns folder."""
    if INSTALLED_MODE:
        return INSTALLED
    for n in (names or PINNED):
        _unpack(n, PINNED[n])
    return UNPACKED / "AddOns"


def installed_version(name, base=None):
    base = pathlib.Path(base or INSTALLED) / name
    for toc in sorted(base.glob("*.toc")):
        m = re.search(r"^## Version:\s*(\S+)", toc.read_text(encoding="utf-8", errors="replace"), re.M)
        if m:
            return m.group(1)
    return None


def save(name, base=None, files=None, version=None):
    """Zip an installed addon's .toc and .lua files (or these files,
    relative to its folder) as a new saved copy."""
    src = pathlib.Path(base or INSTALLED) / name
    version = version or installed_version(name, base)
    if not version:
        sys.exit("No version in %s's .toc" % src)
    if files is None:
        files = [p.relative_to(src).as_posix() for p in sorted(src.rglob("*"))
                 if p.is_file() and p.suffix.lower() in (".lua", ".toc")]
    SNAPSHOTS.mkdir(parents=True, exist_ok=True)
    z = SNAPSHOTS / ("%s-%s.zip" % (name, version))
    with zipfile.ZipFile(z, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as f:
        for rel in sorted(set(files)):
            info = zipfile.ZipInfo(rel, date_time=(2026, 1, 1, 0, 0, 0))   # same bytes every time
            info.compress_type = zipfile.ZIP_DEFLATED
            f.writestr(info, (src / rel).read_bytes())
    return z, version


def main():
    import argparse
    ap = argparse.ArgumentParser()
    ap.add_argument("--list", action="store_true")
    ap.add_argument("--save", metavar="ADDON")
    ap.add_argument("--from", dest="base", help="the AddOns folder to save from (default: the game's)")
    args = ap.parse_args()
    if args.save:
        z, version = save(args.save, args.base)
        print("saved %s (%d KB). Set PINNED[%r] = %r in %s to use it."
              % (z, z.stat().st_size // 1024, args.save, version, __file__))
    for z in sorted(SNAPSHOTS.glob("*.zip")):
        name, version = z.stem.rsplit("-", 1) if z.stem.count("-") else (z.stem, "")
        mark = "  (read by the tools)" if PINNED.get(name) == version else ""
        print("%-45s %7d KB%s" % (z.name, z.stat().st_size // 1024, mark))


if __name__ == "__main__":
    main()
