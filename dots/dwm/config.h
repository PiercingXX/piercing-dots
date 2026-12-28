/* GitHub.com/PiercingXX
 *
 * dwm with the window keys of Hyprland. dwm has its settings compiled in:
 *   git clone https://git.suckless.org/dwm && cd dwm
 *   cp ~/.config/dwm/config.h . && sudo make clean install
 * App and script keys are in sxhkd/sxhkdrc, startup in autostart.sh.
 */

/* appearance, as in hypr/hyprland/general.lua */
static const unsigned int borderpx = 2;
static const int gap_out           = 12;   /* to the screen edge */
static const int gap_in            = 16;   /* between two windows */
static const unsigned int snap     = 32;
static const int showbar           = 1;
static const int topbar            = 1;
static const char *fonts[]         = { "JetBrainsMono Nerd Font:size=11", "monospace:size=11" };
static const char dmenufont[]      = "JetBrainsMono Nerd Font:size=11";
static const char col_dark[]       = "#1c1c1c";
static const char col_grey[]       = "#666666";
static const char col_text[]       = "#bbbbbb";
static const char col_white[]      = "#ffffff";
static const char *colors[][3]     = {
	/*               fg         bg        border   */
	[SchemeNorm] = { col_text,  col_dark, col_grey  },
	[SchemeSel]  = { col_dark,  col_white, col_white },
};

static const char *tags[] = { "1", "2", "3", "4", "5", "6", "7", "8", "9", "10" };

static const Rule rules[] = {
	/* class          instance  title  tags  isfloating  monitor */
	{ "Pavucontrol",  NULL,     NULL,  0,    1,          -1 },
};

static const float mfact        = 0.5;
static const int nmaster        = 1;
static const int resizehints    = 0;    /* terminals fill their space */
static const int lockfullscreen = 1;
static const int refreshrate    = 120;

/* ---------------------------------------------------------------------------
 * dwindle: every new window takes half of the last one, like on Hyprland.
 * Split i sits between window i and all windows after it.
 * ------------------------------------------------------------------------- */
#define MAXWIN 32
static const float shape     = 4.0 / 3; /* width / height of a centered window */
static const float ultrawide = 2.0;     /* monitors at least this wide for their height */

static int centered;                          /* Super+Alt+C */
static float ratio[LENGTH(tags)][MAXWIN];     /* how far the split is moved off the middle */
static int turned[LENGTH(tags)][MAXWIN];      /* Super+X */
static int across[LENGTH(tags)][MAXWIN];      /* side by side: filled in by dwindle() */
static int room[LENGTH(tags)][MAXWIN];        /* pixels it divides: same */

enum { Left, Down, Up, Right };

static int
workspace(Monitor *m)
{
	unsigned int i;

	for (i = 0; i < LENGTH(tags) - 1 && !(m->tagset[m->seltags] & 1 << i); i++);
	return i;
}

/* tiled windows, oldest first (dwm keeps the newest first); returns how many */
static int
tiled(Monitor *m, Client *list[])
{
	int n = 0, i;
	Client *c;

	for (c = nexttiled(m->clients); c && n < MAXWIN; c = nexttiled(c->next))
		list[n++] = c;
	for (i = 0; i < n / 2; i++) {
		c = list[i];
		list[i] = list[n - 1 - i];
		list[n - 1 - i] = c;
	}
	return n;
}

static void
dwindle(Monitor *m)
{
	Client *list[MAXWIN];
	int i, n = tiled(m, list), ws = workspace(m), first;
	int x = m->wx + gap_out, y = m->wy + gap_out;
	int w = m->ww - 2 * gap_out, h = m->wh - 2 * gap_out;

	if (n == 1 && centered && m->mw >= m->mh * ultrawide) {
		w = MIN(w, m->mh * shape);
		x = m->wx + (m->ww - w) / 2;
	}
	for (i = 0; i < n - 1; i++) {
		across[ws][i] = (w > h) != turned[ws][i];
		room[ws][i] = MAX(1, (across[ws][i] ? w : h) - gap_in);
		first = room[ws][i] * (0.5 + ratio[ws][i]);
		if (across[ws][i]) {
			resize(list[i], x, y, first - 2 * list[i]->bw, h - 2 * list[i]->bw, 0);
			x += first + gap_in;
			w -= first + gap_in;
		} else {
			resize(list[i], x, y, w - 2 * list[i]->bw, first - 2 * list[i]->bw, 0);
			y += first + gap_in;
			h -= first + gap_in;
		}
	}
	if (n)
		resize(list[i], x, y, w - 2 * list[i]->bw, h - 2 * list[i]->bw, 0);
}

static const Layout layouts[] = {
	{ "[@]", dwindle },
	{ "><>", NULL },
	{ "[M]", monocle },
};

/* distance from box a to box b in direction dir, -1 if b isn't there */
static int
distance(int dir, int ax, int ay, int aw, int ah, int bx, int by, int bw, int bh_)
{
	int overlap, away;

	if (dir == Left || dir == Right) {
		overlap = MIN(ay + ah, by + bh_) - MAX(ay, by);
		away = dir == Left ? (2 * ax + aw) - (2 * bx + bw) : (2 * bx + bw) - (2 * ax + aw);
	} else {
		overlap = MIN(ax + aw, bx + bw) - MAX(ax, bx);
		away = dir == Up ? (2 * ay + ah) - (2 * by + bh_) : (2 * by + bh_) - (2 * ay + ah);
	}
	return overlap > 0 && away > 0 ? away : -1;
}

/* the window next to the focused one; the last used one if there are several */
static Client *
neighbour(int dir, int tiledonly)
{
	Client *c, *s = selmon->sel, *best = NULL;
	int d, min = 0;

	for (c = selmon->stack; s && c; c = c->snext) {
		if (c == s || !ISVISIBLE(c) || (tiledonly && c->isfloating))
			continue;
		d = distance(dir, s->x, s->y, s->w, s->h, c->x, c->y, c->w, c->h);
		if (d > 0 && (!best || d < min)) {
			best = c;
			min = d;
		}
	}
	return best;
}

static Monitor *
nextmon(int dir)
{
	Monitor *m, *s = selmon, *best = NULL;
	int d, min = 0;

	for (m = mons; m; m = m->next) {
		if (m == s)
			continue;
		d = distance(dir, s->mx, s->my, s->mw, s->mh, m->mx, m->my, m->mw, m->mh);
		if (d > 0 && (!best || d < min)) {
			best = m;
			min = d;
		}
	}
	return best;
}

static void
gotomon(Monitor *m, Client *c)
{
	if (selmon->sel)
		unfocus(selmon->sel, 0);
	selmon = m;
	focus(c);
	restack(m);
}

static void
focusdir(const Arg *arg)
{
	Client *c;
	Monitor *m;

	if (selmon->sel && selmon->sel->isfullscreen)
		return;
	if ((c = neighbour(arg->i, 0))) {
		focus(c);
		restack(selmon);
	} else if ((m = nextmon(arg->i)))
		gotomon(m, NULL);
}

static void
movedir(const Arg *arg)
{
	Client *s = selmon->sel, *c, *t, **ps, **pc;
	Monitor *m;

	if (!s || s->isfullscreen)
		return;
	if (s->isfloating) {
		resize(s, s->x + (arg->i == Right) * 100 - (arg->i == Left) * 100,
			s->y + (arg->i == Down) * 100 - (arg->i == Up) * 100, s->w, s->h, 1);
		return;
	}
	if ((c = neighbour(arg->i, 1))) {
		/* trade places in the list of windows */
		for (ps = &selmon->clients; *ps != s; ps = &(*ps)->next);
		for (pc = &selmon->clients; *pc != c; pc = &(*pc)->next);
		*ps = c;
		*pc = s;
		t = s->next;
		s->next = c->next;
		c->next = t;
		arrange(selmon);
	} else if ((m = nextmon(arg->i))) {
		sendmon(s, m);
		gotomon(m, s);
	}
}

/* the edge moves the way the key points */
static void
resizedir(const Arg *arg)
{
	Client *list[MAXWIN], *s = selmon->sel;
	int horizontal = arg->i == Left || arg->i == Right;
	int px = arg->i == Left || arg->i == Up ? -100 : 100;
	int i, n, ws = workspace(selmon);
	float r;

	if (!s || s->isfullscreen)
		return;
	if (s->isfloating) {
		resize(s, s->x, s->y, MAX(100, s->w + horizontal * px),
			MAX(100, s->h + !horizontal * px), 1);
		return;
	}
	n = tiled(selmon, list);
	for (i = 0; i < n && list[i] != s; i++);
	for (i = MIN(i, n - 2); i >= 0 && across[ws][i] != horizontal; i--);
	if (i < 0)
		return;
	r = ratio[ws][i] + (float)px / room[ws][i];
	ratio[ws][i] = MAX(-0.4, MIN(0.4, r));
	arrange(selmon);
}

static void
togglesplit(const Arg *arg)
{
	Client *list[MAXWIN];
	int i, n = tiled(selmon, list), ws = workspace(selmon);

	if (n < 2 || !selmon->sel || selmon->sel->isfloating)
		return;
	for (i = 0; i < n - 2 && list[i] != selmon->sel; i++);
	turned[ws][i] = !turned[ws][i];
	arrange(selmon);
}

static void
togglecenter(const Arg *arg)
{
	centered = !centered;
	arrange(NULL);
}

static void
togglefullscreen(const Arg *arg)
{
	if (selmon->sel)
		setfullscreen(selmon->sel, !selmon->sel->isfullscreen);
}

/* cut the program off, without asking it to close */
static void
forcekill(const Arg *arg)
{
	if (!selmon->sel)
		return;
	XGrabServer(dpy);
	XSetErrorHandler(xerrordummy);
	XSetCloseDownMode(dpy, DestroyAll);
	XKillClient(dpy, selmon->sel->win);
	XSync(dpy, False);
	XSetErrorHandler(xerror);
	XUngrabServer(dpy);
}

static void
tagfollow(const Arg *arg)
{
	Client *c = selmon->sel;

	if (!c)
		return;
	tag(arg);
	view(arg);
	focus(c);
	restack(selmon);
}

/* dwm's own spawn() needs these two names */
static char dmenumon[8];
static const char *dmenucmd[] = { "dmenu_run", "-m", dmenumon, "-fn", dmenufont, NULL };

#define MODKEY Mod4Mask
/* focus / Shift moves the window / Alt moves its edge */
#define DIRKEYS(KEY,DIR) \
	{ MODKEY,                 KEY,       focusdir,         {.i = DIR} }, \
	{ MODKEY|ShiftMask,       KEY,       movedir,          {.i = DIR} }, \
	{ MODKEY|Mod1Mask,        KEY,       resizedir,        {.i = DIR} },
/* go there / Shift takes the window along / Alt sends it and stays */
#define TAGKEYS(KEY,TAG) \
	{ MODKEY,                 KEY,       view,             {.ui = 1 << TAG} }, \
	{ MODKEY|ShiftMask,       KEY,       tagfollow,        {.ui = 1 << TAG} }, \
	{ MODKEY|Mod1Mask,        KEY,       tag,              {.ui = 1 << TAG} },

static const Key keys[] = {
	{ MODKEY,                 XK_q,      killclient,       {0} },
	{ MODKEY|ShiftMask,       XK_q,      forcekill,        {0} },
	{ MODKEY,                 XK_f,      togglefloating,   {0} },
	{ MODKEY|ShiftMask,       XK_f,      togglefullscreen, {0} },
	{ MODKEY,                 XK_x,      togglesplit,      {0} },
	{ MODKEY|Mod1Mask,        XK_c,      togglecenter,     {0} },
	{ MODKEY,                 XK_r,      togglebar,        {0} },
	{ MODKEY|ShiftMask,       XK_c,      quit,             {0} },
	DIRKEYS(                  XK_h,      Left)
	DIRKEYS(                  XK_j,      Down)
	DIRKEYS(                  XK_k,      Up)
	DIRKEYS(                  XK_l,      Right)
	DIRKEYS(                  XK_Left,   Left)
	DIRKEYS(                  XK_Down,   Down)
	DIRKEYS(                  XK_Up,     Up)
	DIRKEYS(                  XK_Right,  Right)
	TAGKEYS(                  XK_1,      0)
	TAGKEYS(                  XK_2,      1)
	TAGKEYS(                  XK_3,      2)
	TAGKEYS(                  XK_4,      3)
	TAGKEYS(                  XK_5,      4)
	TAGKEYS(                  XK_6,      5)
	TAGKEYS(                  XK_7,      6)
	TAGKEYS(                  XK_8,      7)
	TAGKEYS(                  XK_9,      8)
	TAGKEYS(                  XK_0,      9)
};

static const Button buttons[] = {
	/* click        mask     button    function         argument */
	{ ClkTagBar,    0,       Button1,  view,            {0} },
	{ ClkTagBar,    0,       Button3,  toggleview,      {0} },
	{ ClkLtSymbol,  0,       Button1,  setlayout,       {0} },
	{ ClkClientWin, MODKEY,  Button1,  movemouse,       {0} },
	{ ClkClientWin, MODKEY,  Button3,  resizemouse,     {0} },
};
