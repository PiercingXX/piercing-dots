# GitHub.com/PiercingXX
"""Hyprland's layout for qtile: every new window takes half of the last one.

Split i sits between window i and all windows after it.
"""

from __future__ import annotations

from libqtile.command.base import expose_command
from libqtile.layout.base import Layout

SHAPE = 4 / 3  # width / height of a centered window
ULTRAWIDE = 2  # screens at least this wide for their height


class Dwindle(Layout):
    defaults = [
        ("border_focus", "#ffffff", "Border of the focused window."),
        ("border_normal", "#666666", "Border of the other windows."),
        ("border_width", 2, "Border width."),
        ("margin", 6, "Half the space between two windows."),
        ("outer", 10, "Extra space along the edges of the screen."),
    ]

    centered = False  # one switch for all workspaces

    def __init__(self, **config):
        Layout.__init__(self, **config)
        self.add_defaults(Dwindle.defaults)
        self._reset()

    def _reset(self):
        self.clients = []
        self.focused = None
        self.ratio = {}  # split -> how far off the middle
        self.turned = set()  # splits turned with Super+X
        self.across = {}  # what the last arrange made of each split
        self.room = {}

    def clone(self, group):
        c = Layout.clone(self, group)
        c._reset()
        return c

    # --- windows ---
    def add_client(self, client):
        if client not in self.clients:
            self.clients.append(client)

    def remove(self, client):
        if client not in self.clients:
            return None
        i = self.clients.index(client)
        self.clients.remove(client)
        if self.focused is client:
            self.focused = None
        return self.clients[min(i, len(self.clients) - 1)] if self.clients else None

    def swap(self, c1, c2):
        i, j = self.clients.index(c1), self.clients.index(c2)
        self.clients[i], self.clients[j] = c2, c1
        self.group.layout_all()

    def get_windows(self):
        return list(self.clients)

    def info(self):
        return dict(Layout.info(self), clients=[c.name for c in self.clients])

    # --- placing ---
    def _areas(self, rect):
        n = len(self.clients)
        o = self.outer
        x, y, w, h = rect.x + o, rect.y + o, rect.width - 2 * o, rect.height - 2 * o
        screen = self.group.screen
        if (
            n == 1
            and Dwindle.centered
            and screen
            and screen.width >= screen.height * ULTRAWIDE
        ):
            width = min(w, int(screen.height * SHAPE))
            x, w = x + (w - width) // 2, width
        areas = []
        for i in range(n - 1):
            across = (w > h) != (i in self.turned)
            room = w if across else h
            first = int(room * (0.5 + self.ratio.get(i, 0)))
            self.across[i], self.room[i] = across, room
            if across:
                areas.append((x, y, first, h))
                x, w = x + first, w - first
            else:
                areas.append((x, y, w, first))
                y, h = y + first, h - first
        areas.append((x, y, w, h))
        return areas

    def configure(self, client, screen_rect):
        if client not in self.clients:
            client.hide()
            return
        x, y, w, h = self._areas(screen_rect)[self.clients.index(client)]
        b = self.border_width
        client.place(
            x,
            y,
            w - 2 * b,
            h - 2 * b,
            b,
            self.border_focus if client.has_focus else self.border_normal,
            margin=self.margin,
        )
        client.unhide()

    # --- keys ---
    def _split(self):
        """The split nearest to the focused window, None when it is alone."""
        if self.focused not in self.clients or len(self.clients) < 2:
            return None
        return min(self.clients.index(self.focused), len(self.clients) - 2)

    @expose_command()
    def resize(self, direction: str, step: int = 100) -> None:
        """The edge moves the way the key points."""
        split = self._split()
        if split is None:
            return
        across = direction in ("left", "right")
        px = -step if direction in ("left", "up") else step
        for i in range(split, -1, -1):
            if self.across.get(i) == across:
                self.ratio[i] = max(-0.4, min(0.4, self.ratio.get(i, 0) + px / self.room[i]))
                self.group.layout_all()
                return

    @expose_command()
    def toggle_split(self) -> None:
        split = self._split()
        if split is not None:
            self.turned ^= {split}
            self.group.layout_all()

    # --- focus, as qtile's group asks for it ---
    def focus(self, client):
        self.focused = client

    def focus_first(self):
        return self.clients[0] if self.clients else None

    def focus_last(self):
        return self.clients[-1] if self.clients else None

    def _neighbour(self, win, step):
        if win not in self.clients:
            return None
        i = self.clients.index(win) + step
        return self.clients[i] if 0 <= i < len(self.clients) else None

    def focus_next(self, win):
        return self._neighbour(win, 1)

    def focus_previous(self, win):
        return self._neighbour(win, -1)

    @expose_command()
    def next(self) -> None:
        self.group.focus(self.focus_next(self.focused) or self.focus_first())

    @expose_command()
    def previous(self) -> None:
        self.group.focus(self.focus_previous(self.focused) or self.focus_last())
