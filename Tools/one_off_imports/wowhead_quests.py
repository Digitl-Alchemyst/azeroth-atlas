"""Reads Wowhead Forever's Quick Facts (side, races, level, giver, turn-in)
for a list of quest ids. 2026-12-02, from the user's Playwright starter.

    pip install playwright
    python -m playwright install chromium
    python Tools/one_off_imports/wowhead_quests.py ids.txt Tools/one_off_imports/snapshots/wowhead/quests.json [--headed]
    python Tools/one_off_imports/gen_wowhead_side.py          # -> Tools/quest_db/seed/QuestDBWowhead.lua

ids.txt: quest ids, whitespace-separated. The output is a JSON object keyed
by quest id; ids already in it are skipped, so a stopped run resumes and new
ids can be added to the same file.

Plain HTTP gets 403 from Wowhead (an AWS WAF challenge); a real browser
passes the challenge once and keeps its cookie for the run. Quick Facts are
in the page's WH.markup.printHtml("[ul][li]Side: Both[/li]...") call. One
page every DELAY seconds, to go easy on the site.

After a few dozen pages Wowhead asks "Let's confirm you are human" (a
CAPTCHA). Headless, the run stops there; with --headed the browser window
waits for a person to solve it, then carries on. The browser profile is
kept (PROFILE), so a solved CAPTCHA's cookie lasts into the next run.
"""
import json
import os
import re
import sys
import time

from playwright.sync_api import sync_playwright

PROFILE = os.path.join(os.environ.get("LOCALAPPDATA", "."), "AzerothAtlas", "wowhead-profile")
CAPTCHA = "confirm you are human"
UA = "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0 Safari/537.36"
BS = chr(92)
DELAY = 5.0


def strip(m):
    m = m.replace(BS + "/", "/").replace(BS + '"', '"')
    m = re.sub(r"\[/?(?:span|color|url|icon|small|acronym|b|tooltip)[^\]]*\]", "", m)
    return m.strip()


def parse(html):
    m = re.search(r'WH\.markup\.printHtml\("(\[ul\].*?)",\s*"infobox-contents', html)
    if not m:
        return None
    raw = m.group(1).replace(BS + "/", "/")
    facts = [strip(li) for li in re.findall(r"\[li\](.*?)\[/li\]", raw)]
    d = {"facts": facts}
    for f in facts:
        if f.startswith("Side:"):
            d["side"] = f[5:].strip()
        elif f.startswith("Races:") or f.startswith("Race:"):
            d["races"] = f.split(":", 1)[1].strip()
        elif f.startswith("Level:"):
            d["level"] = f[6:].strip()
        elif f.startswith("Requires level"):
            d["minlevel"] = f[14:].strip()
    for key, icon in (("start", "quest-start"), ("end", "quest-end")):
        mm = re.search(r"\[icon name=%s\][^\[]*\[url=/forever/(npc|object|item)=(\d+)" % icon, raw)
        if mm:
            d[key] = "%s:%s" % (mm.group(1), mm.group(2))
    return d


def done(d):
    return d and "error" not in d and CAPTCHA not in (d.get("title") or "").lower()


def main():
    args = [a for a in sys.argv[1:] if not a.startswith("--")]
    headed = "--headed" in sys.argv
    ids = [int(x) for x in open(args[0]).read().split()]
    out_path = args[1]
    res = json.load(open(out_path)) if os.path.exists(out_path) else {}
    with sync_playwright() as p:
        ctx = p.chromium.launch_persistent_context(PROFILE, headless=not headed, user_agent=UA, locale="en-US")
        page = ctx.pages[0] if ctx.pages else ctx.new_page()
        for n, qid in enumerate(ids):
            if done(res.get(str(qid))):
                continue
            try:
                page.goto("https://www.wowhead.com/forever/quest=%d" % qid, wait_until="domcontentloaded", timeout=60000)
                if CAPTCHA in page.title().lower():
                    if not headed:
                        print("CAPTCHA at quest %d: stopped. Run again with --headed and solve it in the window." % qid)
                        break
                    print("CAPTCHA at quest %d: solve it in the browser window..." % qid, flush=True)
                    for _ in range(600):
                        time.sleep(1)
                        if CAPTCHA not in page.title().lower():
                            break
                    page.goto("https://www.wowhead.com/forever/quest=%d" % qid, wait_until="domcontentloaded", timeout=60000)
                d = None
                for _ in range(20):
                    html = page.content()
                    d = parse(html)
                    if d:
                        break
                    t = page.title().lower()
                    if t and ("not found" in t or "doesn't exist" in html):
                        break
                    time.sleep(1)
                d = d or {"missing": True}
                d["title"] = page.title()
            except Exception as e:
                d = {"error": str(e)[:200]}
            res[str(qid)] = d
            with open(out_path, "w") as f:
                json.dump(res, f, indent=1, sort_keys=True)
            print(n + 1, len(ids), qid, d.get("side"), d.get("races", ""), d.get("error", ""), d.get("title", ""), flush=True)
            time.sleep(DELAY)
        ctx.close()


if __name__ == "__main__":
    main()
