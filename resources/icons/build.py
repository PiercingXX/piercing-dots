#!/usr/bin/env python3
"""Draws the PiercingXX folder icon theme into resources/icons/PiercingXX.

Only needed after changing a drawing here; install.sh copies the finished files.
Everything this theme does not draw (apps, files, devices) comes from Papirus.
Needs python-gobject and GTK 4 (used to read SVG paths).
"""
import math
import pathlib
import shutil

import gi

gi.require_version("Gsk", "4.0")
from gi.repository import Gsk  # noqa: E402

OUT = pathlib.Path(__file__).resolve().parent / "PiercingXX"

FILL = "#2C2C31"
LINE = "#FFFFFF"

# Symbols on a 24 unit grid. "p" is a stroked path, "r" x y w h radius,
# "c" cx cy r, "dot" a filled cx cy r.
GLYPHS = {
    "home": ["p M7.5 2.5l9 9M7.5 11.5l9-9M7.5 10.5l9 9M7.5 19.5l9-9M6.7 22.8h10.6"],
    "desktop": ["r 4 4 6.5 6.5 1", "r 13.5 4 6.5 6.5 1", "r 4 13.5 6.5 6.5 1", "r 13.5 13.5 6.5 6.5 1"],
    "documents": ["p M14 3H6a1 1 0 0 0-1 1v16a1 1 0 0 0 1 1h12a1 1 0 0 0 1-1V8z", "p M14 3v5h5"],
    "download": ["p M12 4v11M7 10l5 5 5-5M4 20h16"],
    "music": ["c 6.5 18 2.5", "c 16.5 16 2.5", "p M9 18V6l10-2v12"],
    "pictures": ["r 3 4 18 16 1", "p M3 17l5-5 7 7M14 16l2-2 5 5", "c 16 8.5 1.5"],
    "videos": ["p M8 5v14l11-7z"],
    "public": ["c 9 8 3.5", "p M3 19c0-3.3 2.7-5 6-5s6 1.7 6 5", "p M15.5 4.5a3.5 3.5 0 0 1 0 7M17.5 14c2.2.5 3.5 2.2 3.5 5"],
    "templates": ["r 8 8 12 12 1", "p M16 8V5a1 1 0 0 0-1-1H5a1 1 0 0 0-1 1v10a1 1 0 0 0 1 1h3"],
    "projects": ["p M8 7l-5 5 5 5M16 7l5 5-5 5"],
    "git": ["c 7 5.5 2", "c 7 18.5 2", "c 17 8.5 2", "p M7 7.5v9M17 10.5c0 3.5-10 1.5-10 6"],
    "key": ["c 8 16 4", "p M11 13l8-8M16 8l2 2M14 10l2 2"],
    "lock": ["r 5 11 14 9 1", "p M8 11V8a4 4 0 0 1 8 0v3"],
    "phone": ["r 7 3 10 18 1.5", "p M11 18h2"],
    "tools": ["p M4 7h9M17 7h3M4 17h3M11 17h9", "c 15 7 2", "c 9 17 2"],
    "log": ["p M9 6h11M9 12h11M9 18h11", "dot 4.5 6 1.25", "dot 4.5 12 1.25", "dot 4.5 18 1.25"],
    "chat": ["p M4 5h16v11H9l-5 4z"],
    "server": ["r 4 4 16 7 1", "r 4 13 16 7 1", "dot 8 7.5 1", "dot 8 16.5 1"],
    "recent": ["c 12 12 8.5", "p M12 7v5l3 3"],
    "backup": ["p M4 8h15M15 4l4 4-4 4", "p M20 16H5M9 12l-4 4 4 4"],
    "search": ["c 10.5 10.5 6", "p M15 15l5 5"],
    "bookmark": ["p M6 4h12v16l-6-4.5L6 20z"],
    "trash": ["p M4 7h16M10 4h4", "p M6.5 7v12a1 1 0 0 0 1 1h9a1 1 0 0 0 1-1V7", "p M10 11v5M14 11v5"],
    "folder": ["p M3 7a1 1 0 0 1 1-1h5l2 2h9a1 1 0 0 1 1 1v9a1 1 0 0 1-1 1H4a1 1 0 0 1-1-1z"],
}

# Symbol -> icon names that wear it; the first is the file, the rest link to it.
NAMES = {
    "": ["folder", "inode-directory", "folder-open", "folder_open", "gtk-directory", "stock_folder", "stock_open"],
    "home": ["user-home", "folder-home", "folder_home", "gnome-home"],
    "desktop": ["user-desktop", "folder-desktop", "desktop"],
    "documents": ["folder-documents", "folder-text", "folder-txt"],
    "download": ["folder-download", "folder-downloads"],
    "music": ["folder-music", "folder-sound", "library-music"],
    "pictures": ["folder-pictures", "folder-picture", "folder-images", "folder-image", "folder-photo", "folder-photos", "folder-camera"],
    "videos": ["folder-videos", "folder-video", "folder-videocamera"],
    "public": ["folder-publicshare", "folder-public"],
    "templates": ["folder-templates"],
    "projects": ["folder-projects", "folder-development", "folder-code"],
    "git": ["folder-git", "folder-github", "folder-gitlab"],
    "key": ["folder-private", "folder-key"],
    "lock": ["folder-locked", "folder-encrypted"],
    "phone": ["folder-android", "folder-phone"],
    "tools": ["folder-script", "folder-tools"],
    "log": ["folder-log"],
    "chat": ["folder-chat"],
    "server": ["folder-remote", "folder-network", "folder-server", "network-workgroup"],
    "recent": ["folder-recent", "folder-temp"],
    "backup": ["folder-backup"],
    "search": ["folder-saved-search"],
    "bookmark": ["user-bookmarks", "folder-bookmark", "folder-bookmarks"],
    "trash": ["user-trash", "user-trash-full", "trashcan_empty", "trashcan_full"],
}

# One-colour versions for sidebars and menus
SYMBOLIC = {
    "folder": ["folder-symbolic", "inode-directory-symbolic"],
    "home": ["user-home-symbolic"],
    "desktop": ["user-desktop-symbolic"],
    "documents": ["folder-documents-symbolic"],
    "download": ["folder-download-symbolic"],
    "music": ["folder-music-symbolic"],
    "pictures": ["folder-pictures-symbolic"],
    "videos": ["folder-videos-symbolic"],
    "public": ["folder-publicshare-symbolic"],
    "templates": ["folder-templates-symbolic"],
    "projects": ["folder-projects-symbolic"],
    "bookmark": ["user-bookmarks-symbolic"],
    "trash": ["user-trash-symbolic", "user-trash-full-symbolic", "trash-symbolic"],
}

# Directory, nominal/min/max size, outline width and strength, symbol width and
# size. Small icons get heavier lines so they still read.
SIZES = [
    ("small", 16, 8, 21, 4.0, 0.54, 4.6, 34),
    ("medium", 32, 22, 47, 2.4, 0.42, 3.2, 30),
    ("large", 64, 48, 1024, 1.7, 0.42, 2.7, 28),
]


def num(v):
    return f"{v:.2f}".rstrip("0").rstrip(".").replace("-0.", "-.") or "0"


def shape(part):
    kind, rest = part.split(" ", 1)
    if kind == "p":
        return f'<path d="{rest}"/>'
    v = rest.split()
    if kind == "r":
        return '<rect x="{}" y="{}" width="{}" height="{}" rx="{}"/>'.format(*v)
    dot = ' fill="#fff" stroke="none"' if kind == "dot" else ""
    return '<circle cx="{}" cy="{}" r="{}"{}/>'.format(*v, dot)


def folder_svg(glyph, outline, strength, width, size, fill=FILL):
    x0, y0, x1, y1, r = 4, 8, 60, 56, 3
    body = (f"M{x0} {y0 + r}a{r} {r} 0 0 1 {r}-{r}h15l5 5H{x1 - r}a{r} {r} 0 0 1 {r} {r}"
            f"V{y1 - r}a{r} {r} 0 0 1-{r} {r}H{x0 + r}a{r} {r} 0 0 1-{r}-{r}z")
    out = ('<svg xmlns="http://www.w3.org/2000/svg" width="64" height="64" viewBox="0 0 64 64">'
           f'<path d="{body}" fill="{fill}" stroke="{LINE}" stroke-opacity="{strength}" '
           f'stroke-width="{outline}" stroke-linejoin="round"/>')
    if glyph:
        s = size / 24
        out += (f'<g transform="translate({num(32 - size / 2)} {num(34.5 - size / 2)}) scale({s:.4f})" fill="none" '
                f'stroke="{LINE}" stroke-width="{num(width / s)}" stroke-linecap="round" stroke-linejoin="round">'
                + "".join(map(shape, GLYPHS[glyph])) + "</g>")
    return out + "</svg>\n"


def disc(x, y, r):
    return f"M{num(x - r)} {num(y)}a{num(r)} {num(r)} 0 1 1 {num(2 * r)} 0a{num(r)} {num(r)} 0 1 1-{num(2 * r)} 0z"


def lines(path):
    """The path as straight segments, curves cut into eight."""
    segs = []

    def step(op, pts, n, weight, *_):
        p = [(q.x, q.y) for q in pts[:n]]
        if op == Gsk.PathOperation.MOVE:
            return True
        if op == Gsk.PathOperation.CONIC:
            bend = [1, 2 * weight, 1]
        else:
            bend = {2: [1, 1], 3: [1, 2, 1], 4: [1, 3, 3, 1]}[n]
        cuts = 1 if n == 2 else 8
        spots = []
        for i in range(cuts + 1):
            t = i / cuts
            k = [c * (1 - t) ** (n - 1 - j) * t ** j for j, c in enumerate(bend)]
            spots.append(tuple(sum(w * q[axis] for w, q in zip(k, p)) / sum(k) for axis in (0, 1)))
        segs.extend(zip(spots, spots[1:]))
        return True

    curves = Gsk.PathForeachFlags
    Gsk.Path.parse(path).foreach(curves.QUAD | curves.CUBIC | curves.CONIC, step)
    return segs


def outline_path(part, w):
    """A stroked part as filled shapes: toolkits recolour fills in symbolic icons, not strokes."""
    kind, rest = part.split(" ", 1)
    h = w / 2
    if kind == "dot":
        x, y, r = map(float, rest.split())
        return disc(x, y, max(r, h))
    if kind == "c":
        x, y, r = map(float, rest.split())
        o, i = r + h, r - h
        return disc(x, y, o) + (f"M{num(x - i)} {num(y)}a{num(i)} {num(i)} 0 1 0 {num(2 * i)} 0"
                                f"a{num(i)} {num(i)} 0 1 0-{num(2 * i)} 0z")
    if kind == "r":
        x, y, a, b, r = map(float, rest.split())
        rest = (f"M{x + r} {y}H{x + a - r}A{r} {r} 0 0 1 {x + a} {y + r}V{y + b - r}A{r} {r} 0 0 1 {x + a - r} {y + b}"
                f"H{x + r}A{r} {r} 0 0 1 {x} {y + b - r}V{y + r}A{r} {r} 0 0 1 {x + r} {y}z")
    out, seen = [], set()
    for (ax, ay), (bx, by) in lines(rest):
        d = math.hypot(bx - ax, by - ay)
        if d < 1e-6:
            continue
        nx, ny = -(by - ay) / d * h, (bx - ax) / d * h
        # same winding as disc(), so overlaps merge instead of cancelling
        out.append(f"M{num(ax - nx)} {num(ay - ny)}L{num(bx - nx)} {num(by - ny)}"
                   f"L{num(bx + nx)} {num(by + ny)}L{num(ax + nx)} {num(ay + ny)}z")
        for x, y in ((ax, ay), (bx, by)):
            k = (round(x, 2), round(y, 2))
            if k not in seen:
                seen.add(k)
                out.append(disc(x, y, h))
    return "".join(out)


def symbolic_svg(glyph):
    d = "".join(outline_path(p, 2) for p in GLYPHS[glyph])
    return ('<svg xmlns="http://www.w3.org/2000/svg" width="16" height="16" viewBox="0 0 24 24">'
            f'<path d="{d}" fill="#222222"/></svg>\n')


def write(directory, names, svg):
    directory.mkdir(parents=True, exist_ok=True)
    first, *links = names
    (directory / f"{first}.svg").write_text(svg)
    for link in links:
        (directory / f"{link}.svg").symlink_to(f"{first}.svg")


def main():
    if OUT.exists():
        shutil.rmtree(OUT)
    index = ["[Icon Theme]", "Name=PiercingXX", "Comment=PiercingXX folders, Papirus for the rest",
             "Inherits=Papirus,Adwaita,hicolor", "Example=folder", "",
             "Directories=" + ",".join([f"{s[0]}/places" for s in SIZES] + ["symbolic/places"])]
    for name, size, low, high, outline, strength, width, glyph_size in SIZES:
        index += ["", f"[{name}/places]", "Context=Places", f"Size={size}", f"MinSize={low}", f"MaxSize={high}", "Type=Scalable"]
        for glyph, names in NAMES.items():
            write(OUT / name / "places", names, folder_svg(glyph, outline, strength, width, glyph_size))
        # the folder something is being dragged onto
        write(OUT / name / "places", ["folder-drag-accept", "folder-visiting"],
              folder_svg("", outline * 1.5, 1, width, glyph_size, fill="#45454C"))
    index += ["", "[symbolic/places]", "Context=Places", "Size=16", "MinSize=8", "MaxSize=1024", "Type=Scalable"]
    for glyph, names in SYMBOLIC.items():
        write(OUT / "symbolic" / "places", names, symbolic_svg(glyph))
    (OUT / "index.theme").write_text("\n".join(index) + "\n")


main()
