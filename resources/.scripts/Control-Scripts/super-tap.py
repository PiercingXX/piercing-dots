#!/usr/bin/env python3
# GitHub.com/PiercingXX
"""X11: a tap on Super opens the app launcher, like on Hyprland.

Listens to raw key events, which arrive whoever has grabbed the key. (xcape
can't see keys grabbed by sxhkd, so there every Super shortcut would open the
launcher too.) Only key and button presses wake it, not mouse movement.
"""
import ctypes as c
import fcntl
import os
import subprocess
import sys
from ctypes.util import find_library

SUPER_L, SUPER_R = 0xFFEB, 0xFFEC
GENERIC_EVENT = 35
RAW_KEY_PRESS, RAW_KEY_RELEASE, RAW_BUTTON_PRESS = 13, 14, 15
ALL_MASTER_DEVICES = 1
LAUNCHER = os.path.join(os.path.dirname(os.path.realpath(__file__)), "wm-app-launcher.sh")


class Mask(c.Structure):
    _fields_ = [("deviceid", c.c_int), ("mask_len", c.c_int), ("mask", c.POINTER(c.c_ubyte))]


class RawEvent(c.Structure):
    _fields_ = [("type", c.c_int), ("serial", c.c_ulong), ("send_event", c.c_int),
                ("display", c.c_void_p), ("extension", c.c_int), ("evtype", c.c_int),
                ("time", c.c_ulong), ("deviceid", c.c_int), ("sourceid", c.c_int),
                ("detail", c.c_int)]


class Cookie(c.Structure):
    _fields_ = [("type", c.c_int), ("serial", c.c_ulong), ("send_event", c.c_int),
                ("display", c.c_void_p), ("extension", c.c_int), ("evtype", c.c_int),
                ("cookie", c.c_uint), ("data", c.POINTER(RawEvent))]


class Event(c.Union):
    _fields_ = [("cookie", Cookie), ("pad", c.c_long * 24)]


# One per display
lock = open(os.path.join(os.environ.get("XDG_RUNTIME_DIR", "/tmp"),
                         f"super-tap-{os.getuid()}-{os.environ.get('DISPLAY', '').replace('/', '_')}.lock"), "w")
try:
    fcntl.flock(lock, fcntl.LOCK_EX | fcntl.LOCK_NB)
except OSError:
    sys.exit(0)

x11 = c.CDLL(find_library("X11") or "libX11.so.6")
xi = c.CDLL(find_library("Xi") or "libXi.so.6")
x11.XOpenDisplay.restype = c.c_void_p
x11.XDefaultRootWindow.restype = c.c_ulong
x11.XDefaultRootWindow.argtypes = [c.c_void_p]
x11.XQueryExtension.argtypes = [c.c_void_p, c.c_char_p] + [c.POINTER(c.c_int)] * 3
x11.XKeysymToKeycode.argtypes = [c.c_void_p, c.c_ulong]
x11.XKeysymToKeycode.restype = c.c_ubyte
x11.XNextEvent.argtypes = [c.c_void_p, c.POINTER(Event)]
x11.XGetEventData.argtypes = x11.XFreeEventData.argtypes = [c.c_void_p, c.POINTER(Cookie)]
x11.XSync.argtypes = [c.c_void_p, c.c_int]
xi.XIQueryVersion.argtypes = [c.c_void_p, c.POINTER(c.c_int), c.POINTER(c.c_int)]
xi.XISelectEvents.argtypes = [c.c_void_p, c.c_ulong, c.POINTER(Mask), c.c_int]

dpy = x11.XOpenDisplay(None)
if not dpy:
    sys.exit("super-tap: no X display")
opcode, unused1, unused2 = c.c_int(), c.c_int(), c.c_int()
major, minor = c.c_int(2), c.c_int(2)
if (not x11.XQueryExtension(dpy, b"XInputExtension", opcode, unused1, unused2)
        or xi.XIQueryVersion(dpy, major, minor) != 0):
    sys.exit("super-tap: needs XInput 2")

bits = (c.c_ubyte * 2)()
for ev in (RAW_KEY_PRESS, RAW_KEY_RELEASE, RAW_BUTTON_PRESS):
    bits[ev >> 3] |= 1 << (ev & 7)
xi.XISelectEvents(dpy, x11.XDefaultRootWindow(dpy), Mask(ALL_MASTER_DEVICES, 2, bits), 1)
x11.XSync(dpy, 0)

event = Event()
tap = False
while True:
    x11.XNextEvent(dpy, event)
    cookie = event.cookie
    if cookie.type != GENERIC_EVENT or cookie.extension != opcode.value or not x11.XGetEventData(dpy, cookie):
        continue
    kind, detail = cookie.evtype, cookie.data.contents.detail
    x11.XFreeEventData(dpy, cookie)
    supers = {x11.XKeysymToKeycode(dpy, SUPER_L), x11.XKeysymToKeycode(dpy, SUPER_R)}
    if kind == RAW_KEY_PRESS:
        tap = detail in supers
    elif kind == RAW_BUTTON_PRESS:
        tap = False
    elif detail in supers:
        if tap:
            subprocess.Popen(["bash", LAUNCHER], start_new_session=True)
        tap = False
