"""Check that a change touched only comments.

    python Tools/tests/comments_only.py [base]      (base defaults to HEAD)

For every changed .lua, .xml and .toc file, compares the code with
comments and whitespace removed against the same file at `base`. Prints
any file whose code differs, and exits 1 if there is one. Used when
cleaning up comments: the code must come out byte-for-byte the same.
"""
import pathlib
import re
import subprocess
import sys

ROOT = pathlib.Path(__file__).resolve().parents[2]


def lua_tokens(src):
    """Lua 5.1 tokens, comments dropped. Strings and numbers kept verbatim."""
    out, i, n = [], 0, len(src)
    long_open = re.compile(r"\[(=*)\[")
    while i < n:
        c = src[i]
        if c in " \t\r\n\f\v":
            i += 1
        elif src.startswith("--", i):
            m = long_open.match(src, i + 2)
            if m:
                close = "]" + m.group(1) + "]"
                j = src.find(close, m.end())
                i = n if j < 0 else j + len(close)
            else:
                j = src.find("\n", i)
                i = n if j < 0 else j
        elif c == "[" and long_open.match(src, i):
            m = long_open.match(src, i)
            close = "]" + m.group(1) + "]"
            j = src.find(close, m.end())
            j = n if j < 0 else j + len(close)
            out.append(src[i:j])
            i = j
        elif c in "\"'":
            j = i + 1
            while j < n and src[j] != c:
                j += 2 if src[j] == "\\" else 1
            out.append(src[i:j + 1])
            i = j + 1
        elif c.isalpha() or c == "_":
            m = re.compile(r"[A-Za-z_0-9]+").match(src, i)
            out.append(m.group(0))
            i = m.end()
        elif c.isdigit() or (c == "." and i + 1 < n and src[i + 1].isdigit()):
            m = re.compile(r"0[xX][0-9a-fA-F]+|(\d+\.?\d*|\.\d+)([eE][+-]?\d+)?").match(src, i)
            out.append(m.group(0))
            i = m.end()
        else:
            for op in ("...", "..", "==", "~=", "<=", ">="):
                if src.startswith(op, i):
                    out.append(op)
                    i += len(op)
                    break
            else:
                out.append(c)
                i += 1
    return out


def xml_tokens(src):
    return re.sub(r"<!--.*?-->", "", src, flags=re.S).split()


def toc_tokens(src):
    # "##" lines are metadata the game reads; "#" lines are comments.
    return [l.strip() for l in src.splitlines()
            if l.strip() and not (l.lstrip().startswith("#") and not l.lstrip().startswith("##"))]


TOKENIZERS = {".lua": lua_tokens, ".xml": xml_tokens, ".toc": toc_tokens}


def main():
    base = sys.argv[1] if len(sys.argv) > 1 else "HEAD"
    changed = subprocess.run(["git", "diff", "--name-only", base, "--"], cwd=ROOT,
                             capture_output=True, text=True, check=True).stdout.split()
    bad, checked = [], 0
    for rel in changed:
        tok = TOKENIZERS.get(pathlib.Path(rel).suffix.lower())
        path = ROOT / rel
        if not tok or not path.exists():
            continue
        old = subprocess.run(["git", "show", f"{base}:{rel}"], cwd=ROOT, capture_output=True, check=True).stdout
        new = path.read_bytes()
        checked += 1
        a = tok(old.decode("utf-8", errors="surrogateescape"))
        b = tok(new.decode("utf-8", errors="surrogateescape"))
        if a != b:
            k = next((k for k in range(min(len(a), len(b))) if a[k] != b[k]), min(len(a), len(b)))
            bad.append(f"{rel}: code differs at token {k}: {a[k:k + 5]} -> {b[k:k + 5]}")
    for line in bad:
        print(line)
    print(f"comments_only: {checked} changed code files checked, {len(bad)} with code changes")
    sys.exit(1 if bad else 0)


if __name__ == "__main__":
    main()
