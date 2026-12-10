"""Copy the addon into the game's AddOns folder for testing.

    npm run deploy            (or: python Tools/deploy.py)
    npm run deploy:dry        show what would change, change nothing

Copies what the release zip holds (see addon_files.py): what the game
loads, plus Docs and Screenshots; no tools or git files. Only changed
files are copied. Files in the game copy that are no longer in the repo
are removed, so the game folder matches the release exactly. (Until
2026-12-10 it left Docs and Screenshots out; then the CurseForge app,
which recognises an installed addon by every file in its folder, saw
the deployed copy as different from the 2.0.0 it had.) The Collector companion is
installed and kept up to date; the Export companion is updated only if
already installed.

The AddOns folder defaults to WoW Forever's; set AZEROTHATLAS_ADDONS
or pass --addons to use another.
"""
import argparse
import filecmp
import os
import pathlib
import shutil
import sys

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import addon_files as af  # noqa: E402

DEFAULT_ADDONS = r"G:\World of Warcraft\_forever_\Interface\AddOns"


def same(src, dst, dry):
    """True if dst already holds src's bytes. Size and time first (fast);
    if only the time differs, compare contents and fix the time so the
    next run takes the fast path."""
    if not dst.is_file():
        return False
    a, b = src.stat(), dst.stat()
    if a.st_size != b.st_size:
        return False
    if abs(a.st_mtime - b.st_mtime) < 2:
        return True
    if not filecmp.cmp(src, dst, shallow=False):
        return False
    if not dry:
        shutil.copystat(src, dst)
    return True


def sync(src_base, files, dest, dry):
    """Mirror `files` (relative to src_base) into dest. Returns counts."""
    new = updated = unchanged = 0
    new_code = []
    for rel in files:
        s, d = src_base / rel, dest / rel
        if same(s, d, dry):
            unchanged += 1
            continue
        if d.exists():
            updated += 1
        else:
            new += 1
            if rel.lower().endswith((".lua", ".xml", ".toc")):
                new_code.append(rel)
        print(("  would copy " if dry else "  copy ") + rel)
        if not dry:
            d.parent.mkdir(parents=True, exist_ok=True)
            shutil.copy2(s, d)

    keep = {f.lower() for f in files}
    removed = []
    if dest.is_dir():
        for p in sorted(dest.rglob("*"), reverse=True):
            rel = p.relative_to(dest).as_posix()
            if p.is_file() and rel.lower() not in keep:
                removed.append(rel)
                if not dry:
                    p.unlink()
            elif p.is_dir() and not dry and not any(p.iterdir()):
                p.rmdir()
    for rel in removed[:15]:
        print(("  would remove " if dry else "  remove ") + rel)
    if len(removed) > 15:
        print(f"  ... and {len(removed) - 15} more")
    return new, updated, unchanged, len(removed), new_code


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--addons", default=os.environ.get("AZEROTHATLAS_ADDONS", DEFAULT_ADDONS),
                    help="the game's Interface\\AddOns folder")
    ap.add_argument("--dry-run", action="store_true", help="show what would change, change nothing")
    args = ap.parse_args()

    addons = pathlib.Path(args.addons)
    if not addons.is_dir():
        sys.exit(f"AddOns folder not found: {addons}\nPass --addons or set AZEROTHATLAS_ADDONS.")

    jobs = [(af.ADDON, af.ROOT, af.release_files(), "AzerothAtlas.toc")]
    for name in af.COMPANIONS:
        if (addons / name).is_dir() or name in af.ALWAYS_INSTALL:
            jobs.append((name, af.companion_dir(name), af.companion_files(name), name + ".toc"))
        else:
            print(f"{name}: not installed in the game, skipped")

    for name, base, files, toc in jobs:
        missing = af.missing_from_load_list(base, toc, files)
        if missing:
            sys.exit(f"{name}: files the game would load are missing:\n  " + "\n  ".join(missing))

    problem = af.quest_db_problem()
    if problem:
        sys.exit("The quest database isn't what the build makes - nothing copied:\n" + problem)

    restart = []
    for name, base, files, _ in jobs:
        dest = addons / name
        print(f"{name} -> {dest}")
        new, updated, unchanged, removed, new_code = sync(base, files, dest, args.dry_run)
        print(f"  {new} new, {updated} updated, {unchanged} unchanged, {removed} removed")
        restart += [f"{name}/{r}" for r in new_code]

    if args.dry_run:
        print("Dry run: nothing changed.")
    elif restart:
        print("New code files, so restart the game fully (/reload doesn't load new files):")
        for r in restart:
            print("  " + r)
    else:
        print("Done. /reload in game.")


if __name__ == "__main__":
    main()
