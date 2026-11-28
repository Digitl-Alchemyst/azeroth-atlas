"""Draws Gfx/ChatIcon.tga: the logo's compass, cut round on a clear
background, 64x64, for the party / raid chat lines Azeroth Atlas sends
(Quest/QuestNotify.lua swaps it in for the raid marker the line starts
with). Made from Docs/Logo/AzerothAtlas-Logo-1024.png (make_logo.py).

Written the way make_chain_icon.py writes Gfx/QuestChain.tga, which the
game is known to read: uncompressed 32-bit, top-left origin.

Run: python Tools/make_chat_icon.py
"""
import os
import struct

from PIL import Image, ImageDraw

SIZE = 64
HERE = os.path.dirname(os.path.abspath(__file__))
LOGO = os.path.join(HERE, "..", "Docs", "Logo", "AzerothAtlas-Logo-1024.png")
OUT = os.path.join(HERE, "..", "Gfx", "ChatIcon.tga")


def render():
    src = Image.open(LOGO).convert("RGBA")
    s = src.size[0]
    # make_logo.py's gold bezel reaches 0.455 of the size from the centre.
    r, c = 0.455 * s + 4, s / 2
    img = src.crop((int(c - r), int(c - r), int(c + r), int(c + r)))
    big = img.size[0]
    mask = Image.new("L", (big * 4, big * 4), 0)
    ImageDraw.Draw(mask).ellipse([0, 0, big * 4 - 1, big * 4 - 1], fill=255)
    img.putalpha(mask.resize((big, big), Image.LANCZOS))
    return img.resize((SIZE, SIZE), Image.LANCZOS)


def write_tga(path, img):
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 0x28)
    body = bytearray()
    for r, g, b, a in img.getdata():
        body += bytes((b, g, r, a))
    with open(path, "wb") as f:
        f.write(header + bytes(body))


if __name__ == "__main__":
    write_tga(os.path.normpath(OUT), render())
    print("wrote", os.path.normpath(OUT))
