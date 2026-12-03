"""The WoW client tables we use from wago.tools, kept here as a snapshot
(2026-12-02, user: "bake in everything we got from wago").

wago.tools publishes each game build's own data tables (DB2) as CSV: zone
names and world rectangles (UiMap, UiMapAssignment), map art tiles, the
dungeon finder's dungeon list, boss encounters. It's a reference book, not
something the addon talks to: the import tools read these tables and write
our Lua data, and the addon only ever reads that Lua.

The tables we used are saved in snapshots/wago/<product>-<build>/ so every
tool rebuilds from them with no download:
    wowf-1.60.1.71091            WoW Forever's own tables
    wow_classic-5.5.4.71089      MoP Classic's (cave map placement)
A tool's --download flag fetches the newest build into a new folder of its
own (a one-off resync); the folder in use is the PINNED one below until it's
changed here. casc/ in a build's folder holds raw client files by
FileDataID (casc(): models, map tiles, minimap pictures; gen_wmo_cave_maps.py).
"""
import csv
import io
import json
import urllib.request
from pathlib import Path

SNAPSHOTS = Path(__file__).resolve().parent / "snapshots" / "wago"
WAGO = "https://wago.tools/"
PINNED = {"wowf": "1.60.1.71091", "wow_classic": "5.5.4.71089"}


def fetch(url, timeout=300):
    req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (AzerothAtlas data tool)"})
    with urllib.request.urlopen(req, timeout=timeout) as r:
        return r.read().decode("utf-8")


def latest(product):
    """The newest build wago.tools has (downloads)."""
    return json.loads(fetch(WAGO + "api/builds"))[product][0]["version"]


def build(product, download=False):
    """The build to read: the pinned one, or with download the newest."""
    return latest(product) if download else PINNED[product]


def _folder(product, version):
    return SNAPSHOTS / ("%s-%s" % (product, version))


def _text(path, url, download):
    if path.exists():
        return path.read_text(encoding="utf-8")
    if not download:
        raise SystemExit("%s isn't in the snapshot. Run the tool with --download to fetch it "
                         "(and save it there)." % path.relative_to(SNAPSHOTS.parent.parent))
    print("downloading", url)
    text = fetch(url)
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_text(text, encoding="utf-8", newline="")
    return text


def table(name, product, version, download=False):
    """A DB2 table as a list of dicts, from the snapshot (or downloaded into it)."""
    path = _folder(product, version) / (name + ".csv")
    url = "%sdb2/%s/csv?build=%s" % (WAGO, name, version)
    return list(csv.DictReader(io.StringIO(_text(path, url, download))))


def csv_text(name, product, version, download=False):
    """A DB2 table's CSV text, from the snapshot (or downloaded into it)."""
    path = _folder(product, version) / (name + ".csv")
    return _text(path, "%sdb2/%s/csv?build=%s" % (WAGO, name, version), download)


def files(search, product, version, download=False):
    """{fileDataID: path} for the client files whose path holds `search`."""
    slug = search.strip("/").replace("/", "_")
    path = _folder(product, version) / ("files-%s.json" % slug)
    url = "%sapi/files?search=%s&version=%s" % (WAGO, search, version)
    return {int(k): v for k, v in json.loads(_text(path, url, download)).items()}


def casc(fdid, product, version, download=False):
    """A client file's raw bytes by FileDataID (models, map tiles, minimap
    pictures), from the snapshot's casc/ folder (or downloaded into it).
    wago.tools serves any file of a build at api/casc/<id>; it answers 429
    when asked too fast, so a refusal is retried after a pause."""
    import time
    import urllib.error
    path = _folder(product, version) / "casc" / str(fdid)
    if path.exists():
        return path.read_bytes()
    if not download:
        raise SystemExit("%s isn't in the snapshot. Run the tool with --download to fetch it "
                         "(and save it there)." % path.relative_to(SNAPSHOTS.parent.parent))
    url = "%sapi/casc/%d?version=%s" % (WAGO, fdid, version)
    print("downloading", url)
    for attempt in range(8):
        try:
            req = urllib.request.Request(url, headers={"User-Agent": "Mozilla/5.0 (AzerothAtlas data tool)"})
            with urllib.request.urlopen(req, timeout=300) as r:
                data = r.read()
            break
        except urllib.error.HTTPError as e:
            if e.code != 429 or attempt == 7:
                raise
            time.sleep(5 * (attempt + 1))
    path.parent.mkdir(parents=True, exist_ok=True)
    path.write_bytes(data)
    return data
