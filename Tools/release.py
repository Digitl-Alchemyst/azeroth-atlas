"""Build the release zip.

    npm run release           AzerothAtlas-<version>.zip in dist/
    npm run release:dev       a test build, AzerothAtlas-<version>-dev-<commit>.zip

The zip holds three folders, ready to drop into Interface\\AddOns:

    AzerothAtlas/            the addon, its Docs and Screenshots
    AzerothAtlas_Collector/  records the quest data (also runs on its own)
    AzerothAtlas_Export/     the export companion

Nothing else: no .git, .claude, Tools, notes in the repo root,
package.json or dist/ (see addon_files.py). The tests run first, and
the finished zip is checked entry by entry before it is kept.

<version> is "## Version" in AzerothAtlas.toc. A release zip that
already exists is never rebuilt: bump the version first.
"""
import argparse
import collections
import pathlib
import subprocess
import sys
import zipfile

sys.path.insert(0, str(pathlib.Path(__file__).resolve().parent))
import addon_files as af  # noqa: E402

FORBIDDEN_PARTS = {".git", ".claude", "Tools", "Companion", "dist", "node_modules", "__pycache__"}


def git(*args):
    r = subprocess.run(["git", *args], cwd=af.ROOT, capture_output=True, text=True)
    return r.stdout.strip() if r.returncode == 0 else ""


def build_entries():
    """(source path, name in zip) for every file."""
    entries = [(af.ROOT / f, f"{af.ADDON}/{f}") for f in af.release_files()]
    for name in af.COMPANIONS:
        base = af.companion_dir(name)
        entries += [(base / f, f"{name}/{f}") for f in af.companion_files(name)]
    return entries


def verify(zip_path, expected):
    """Re-open the zip and check every entry. Returns a list of problems."""
    problems = []
    tops = {af.ADDON, *af.COMPANIONS}
    with zipfile.ZipFile(zip_path) as z:
        names = z.namelist()
        bad = z.testzip()
        if bad:
            problems.append(f"corrupt entry: {bad}")
    if sorted(names) != sorted(expected):
        problems.append(f"{len(names)} entries in the zip, {len(expected)} expected")
    for n in names:
        parts = n.split("/")
        if "\\" in n:
            problems.append(f"backslash in path: {n}")
        if parts[0] not in tops:
            problems.append(f"outside the addon folders: {n}")
        if FORBIDDEN_PARTS & set(parts[1:]):
            problems.append(f"forbidden folder: {n}")
        if parts[0] == af.ADDON and len(parts) == 2 and parts[1] not in af.GAME_ROOT_FILES:
            problems.append(f"loose file in the addon root: {n}")
    for need in [f"{af.ADDON}/{af.ADDON}.toc", *(f"{c}/{c}.toc" for c in af.COMPANIONS)]:
        if need not in names:
            problems.append(f"missing: {need}")
    return problems, names


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("--dev", action="store_true", help="test build named after the current commit")
    ap.add_argument("--skip-tests", action="store_true", help="don't run Tools/tests/run.py first")
    ap.add_argument("--out", default=str(af.ROOT / "dist"), help="where to write the zip (default dist/)")
    args = ap.parse_args()

    version = af.toc_field(af.ROOT / f"{af.ADDON}.toc", "Version")
    if not version:
        sys.exit("no '## Version' line in AzerothAtlas.toc")
    for name in af.COMPANIONS:
        cv = af.toc_field(af.companion_dir(name) / f"{name}.toc", "Version")
        if cv != version:
            print(f"warning: {name}.toc says version {cv}, the addon says {version}")

    dirty = bool(git("status", "--porcelain"))
    if args.dev:
        sha = git("rev-parse", "--short", "HEAD") or "nogit"
        zip_name = f"{af.ADDON}-{version}-dev-{sha}{'-dirty' if dirty else ''}.zip"
    else:
        zip_name = f"{af.ADDON}-{version}.zip"
        if dirty:
            print("warning: uncommitted changes; the zip holds the files as they are on disk")
        changelog = af.ROOT / "CHANGELOG.md"
        if changelog.is_file() and f"## [{version}]" not in changelog.read_text(encoding="utf-8") \
                and f"## {version}" not in changelog.read_text(encoding="utf-8"):
            print(f"warning: CHANGELOG.md has no section for {version}")

    out_dir = pathlib.Path(args.out)
    zip_path = out_dir / zip_name
    # Zips up to 1.1.1 were kept beside the repo folder, not in dist/.
    shipped = [p for p in (zip_path, af.ROOT.parent / zip_name) if p.exists()]
    if shipped and not args.dev:
        sys.exit(f"{shipped[0]} already exists. A shipped version's zip is never rebuilt:\n"
                 f"bump '## Version' in AzerothAtlas.toc, or use npm run release:dev for a test build.")

    for name, base, files, toc in [(af.ADDON, af.ROOT, af.game_files(), f"{af.ADDON}.toc")] + \
            [(c, af.companion_dir(c), af.companion_files(c), f"{c}.toc") for c in af.COMPANIONS]:
        missing = af.missing_from_load_list(base, toc, files)
        if missing:
            sys.exit(f"{name}: files the game would load are missing:\n  " + "\n  ".join(missing))

    problem = af.quest_db_problem()
    if problem:
        sys.exit("The quest database isn't what the build makes - no zip built:\n" + problem)

    if not args.skip_tests:
        print("Running the tests...")
        r = subprocess.run([sys.executable, str(af.ROOT / "Tools" / "tests" / "run.py")],
                           cwd=af.ROOT, capture_output=True, text=True)
        last = [l for l in r.stdout.splitlines() if l.strip()][-1:] or ["(no output)"]
        print("  " + last[0])
        if r.returncode != 0:
            print(r.stdout[-3000:], r.stderr[-2000:])
            sys.exit("Tests failed: no zip built.")

    entries = build_entries()
    out_dir.mkdir(parents=True, exist_ok=True)
    tmp = zip_path.with_suffix(".part")
    with zipfile.ZipFile(tmp, "w", zipfile.ZIP_DEFLATED, compresslevel=9) as z:
        for src, arc in entries:
            z.write(src, arc)

    problems, names = verify(tmp, [arc for _, arc in entries])
    if problems:
        tmp.unlink()
        sys.exit("The zip failed its checks, so it was deleted:\n  " + "\n  ".join(problems[:30]))
    tmp.replace(zip_path)

    counts = collections.Counter("/".join(n.split("/")[:2]) if n.count("/") > 1 else n.split("/")[0] + "/ (files)"
                                 for n in names)
    print(f"Built {zip_path} ({zip_path.stat().st_size / 1048576:.1f} MB, {len(names)} files):")
    for k in sorted(counts):
        print(f"  {counts[k]:5}  {k}")
    print("Checked: only AzerothAtlas/ and the companions; no .git, .claude, Tools or root notes.")


if __name__ == "__main__":
    main()
