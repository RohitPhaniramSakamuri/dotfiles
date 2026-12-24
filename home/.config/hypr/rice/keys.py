#!/usr/bin/env python3
"""Shortcut map. Reads Hyprland's live shortcuts, so new ones appear by themselves.

A shortcut's description looks like "Section: What it does | extra, search, words".
Keys that don't belong to Hyprland are in keys-extra.json.   Test search: keys.py --search "text"
"""
import json, re, subprocess, sys
from pathlib import Path

HERE = Path(__file__).resolve().parent
ORDER = ["Bar", "Navigation", "Windows", "Workspaces", "Drawers", "Apps", "Screenshots and clipboard",
         "Look", "Sound and screen", "Keyboard lights", "Power"]
OTHER = "Not described yet"
MODS = [(64, "Super"), (4, "Ctrl"), (8, "Alt"), (1, "Shift")]
NAMES = {"left": "←", "right": "→", "up": "↑", "down": "↓", "slash": "/", "period": ".", "comma": ",", "return": "Enter",
         "escape": "Esc", "print": "PrtSc", "space": "Space", "tab": "Tab", "mouse_down": "Scroll down", "mouse_up": "Scroll up",
         "mouse:272": "Drag left button", "mouse:273": "Drag right button", "code:201": "Copilot key",
         "xf86audioraisevolume": "Volume up", "xf86audiolowervolume": "Volume down", "xf86audiomute": "Mute",
         "xf86audiomicmute": "Mic mute", "xf86monbrightnessup": "Brightness up", "xf86monbrightnessdown": "Brightness down",
         "xf86audionext": "Next", "xf86audioprev": "Previous", "xf86audioplay": "Play", "xf86audiopause": "Pause"}


def split_desc(d):
    text, _, words = d.partition("|")
    return text.strip(), words.strip()


def load():
    """Every shortcut as {section, keys, desc, words}, in display order."""
    rows, index = [], {}
    binds = json.loads(subprocess.run(["hyprctl", "binds", "-j"], capture_output=True, text=True, timeout=5).stdout)
    for b in binds:
        raw = b["key"] or f"code:{b['keycode']}"
        key = NAMES.get(raw.lower(), raw.upper() if len(raw) == 1 else raw)
        mods = [n for bit, n in MODS if b["modmask"] & bit]
        if raw.lower() == "code:201":  # the Copilot key presses Super+Shift itself
            mods = []
        desc, words = split_desc(b["description"])
        section, colon, text = desc.partition(":")
        if desc and colon:
            section, desc = section.strip(), text.strip()
        else:
            section = OTHER
            desc = desc or "Runs " + re.sub(r"^HL\.Dispatcher\((.*)\)$", r"\1", b["dispatcher"]).split(":")[0]
            words = words or raw
        # Same action and modifiers: one row, such as Super + 1-9, 0
        same = (section, desc, tuple(mods)) if section != OTHER else None
        if same in index:
            if key not in index[same]["last"]:
                index[same]["last"].append(key)
            continue
        row = {"section": section, "mods": mods, "last": [key], "desc": desc, "words": words}
        rows.append(row)
        if same:
            index[same] = row
    for r in rows:
        last = r.pop("last")
        joined = "1–9, 0" if last == list("1234567890") else (" " if set(last) <= set("←→↑↓") else " / ").join(last)
        r["keys"] = " + ".join(r.pop("mods") + [joined])
    extra = json.loads((HERE / "keys-extra.json").read_text())
    for section, items in extra.items():
        for keys, d in items:
            desc, words = split_desc(d)
            rows.append({"section": section, "keys": keys, "desc": desc, "words": words})
    rank = {s: i for i, s in enumerate(ORDER)}
    later = {s: len(ORDER) + 1 + i for i, s in enumerate(extra)}
    pos = lambda s: 999 if s == OTHER else rank.get(s, later.get(s, len(ORDER)))
    return sorted(rows, key=lambda r: pos(r["section"]))


# --- Search. Each typed word must match somewhere; descriptions count most, then extra words, section, keys
WEIGHTS = {"desc": 10, "words": 6, "section": 4, "keys": 3}
SKIP = {"a", "an", "the", "to", "of", "how", "do", "i", "my", "and", "is", "in", "for", "+"}


def words_of(s):
    return re.findall(r"[a-z0-9]+|[^\sa-z0-9+|,()]", s.lower())


def typos(a, b, limit):
    """Edit distance where swapping two neighbouring letters is one mistake."""
    if abs(len(a) - len(b)) > limit:
        return limit + 1
    prev2, prev = None, list(range(len(b) + 1))
    for i, x in enumerate(a, 1):
        cur = [i]
        for j, y in enumerate(b, 1):
            c = min(prev[j] + 1, cur[-1] + 1, prev[j - 1] + (x != y))
            if prev2 and i > 1 and j > 1 and x == b[j - 2] and a[i - 2] == y:
                c = min(c, prev2[j - 2] + 1)
            cur.append(c)
        prev2, prev = prev, cur
    return prev[-1]


def quality(token, word):
    if token == word:
        return 1.0
    if word.startswith(token):
        return 0.75 + 0.2 * len(token) / len(word)
    if len(token) >= 3 and token in word:
        return 0.6
    if len(token) >= 4:
        limit = 1 if len(token) < 7 else 2
        d = min(typos(token, word, limit), typos(token, word[:len(token)], limit) + 0.5)
        if d <= limit + 0.5:
            return 0.55 - 0.1 * d
        it = iter(word)  # letters in order, such as "wllppr" for wallpaper
        if token[0] == word[0] and all(ch in it for ch in token) and len(token) * 2 >= len(word):
            return 0.3
    return 0.0


def score(row, tokens):
    fields = {f: words_of(row[f]) for f in WEIGHTS}
    total = 0
    for t in tokens:
        best = max((WEIGHTS[f] * max((quality(t, w) for w in ws), default=0) for f, ws in fields.items()))
        if not best:
            return 0
        total += best
    # Prefer rows where the search covers more of the description
    covered = sum(any(quality(t, w) >= 0.6 for t in tokens) for w in fields["desc"])
    return total / len(tokens) + 2 * covered / max(1, len(fields["desc"]))


MOD_WORDS = {"super": "super", "win": "super", "windows": "super", "ctrl": "ctrl", "control": "ctrl", "alt": "alt", "shift": "shift", "fn": "fn"}


def search_keys(rows, text):
    """A search such as "super l" or "ctrl+shift+c": exact keys, simplest combination first."""
    want = {MOD_WORDS.get(t, t) for t in words_of(text)}
    if not want & set(MOD_WORDS.values()) or len(want) < 2:
        return []
    hits = []
    for i, r in enumerate(rows):
        have = set(words_of(r["keys"]))
        if "1–9" in r["keys"]:
            have |= set("1234567890")
        if want <= have:
            hits.append((len(have - want), i, r))
    return [r for _, _, r in sorted(hits, key=lambda h: h[:2])]


def search(rows, text):
    if exact := search_keys(rows, text):
        return exact
    tokens = [t for t in words_of(text) if t not in SKIP] or words_of(text)
    if not tokens:
        return rows
    hits = [(score(r, tokens), -i, r) for i, r in enumerate(rows)]
    hits = sorted((h for h in hits if h[0] > 0), key=lambda h: h[:2], reverse=True)
    return [r for s, _, r in hits if s >= 0.45 * hits[0][0]]  # hide matches far weaker than the best one


def main():
    import gi
    gi.require_version("Gtk", "4.0")
    from gi.repository import Gdk, GLib, Gtk, Pango

    class App(Gtk.Application):
        def __init__(self):
            super().__init__(application_id="rice.keys")
            self.win, self.rows = None, None

        def do_activate(self):
            if self.win:
                return self.win.present()
            Gtk.Settings.get_default().props.gtk_application_prefer_dark_theme = True
            self.colours, style = Gtk.CssProvider(), Gtk.CssProvider()
            style.load_from_path(str(HERE / "keys.css"))
            for p in (self.colours, style):
                Gtk.StyleContext.add_provider_for_display(Gdk.Display.get_default(), p, Gtk.STYLE_PROVIDER_PRIORITY_USER)
            self.style = style
            self.win = Gtk.ApplicationWindow(application=self, title="Shortcuts", decorated=False)
            box = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
            self.entry = Gtk.SearchEntry(placeholder_text="Search shortcuts", search_delay=0)
            self.entry.connect("search-changed", lambda *_: self.show())
            self.entry.connect("stop-search", self.escape)
            self.list = Gtk.Box(orientation=Gtk.Orientation.VERTICAL)
            self.scroll = Gtk.ScrolledWindow(child=self.list, vexpand=True, hscrollbar_policy=Gtk.PolicyType.NEVER)
            box.append(self.entry)
            box.append(self.scroll)
            self.win.set_child(box)
            keys = Gtk.EventControllerKey(propagation_phase=Gtk.PropagationPhase.CAPTURE)
            keys.connect("key-pressed", self.key)
            self.win.add_controller(keys)
            self.win.connect("notify::is-active", lambda *_: self.win.is_active() and self.refresh())
            self.refresh()
            self.win.present()

        def refresh(self):
            """Each time the drawer opens: current shortcuts, current colours, cursor in the search box."""
            css = HERE / "colors-keys.css"
            if css.exists():
                self.colours.load_from_string(css.read_text())
                self.style.load_from_string(css.read_text() + (HERE / "keys.css").read_text())
            try:
                rows = load()
            except Exception as e:
                rows = [{"section": "Problem", "keys": "", "desc": f"Could not read the shortcuts: {e}", "words": ""}]
            if rows != self.rows:
                self.rows = rows
                self.show()
            self.entry.grab_focus()

        def escape(self, *_):
            if self.entry.get_text():
                self.entry.set_text("")
            else:
                subprocess.Popen(["hyprctl", "dispatch", 'hl.dsp.workspace.toggle_special("keys")'], stdout=subprocess.DEVNULL)

        def key(self, _c, val, _code, _state):
            adj = self.scroll.get_vadjustment()
            step = {Gdk.KEY_Down: 60, Gdk.KEY_Up: -60, Gdk.KEY_Page_Down: adj.get_page_size() * 0.9, Gdk.KEY_Page_Up: -adj.get_page_size() * 0.9}.get(val)
            if step is None:
                return False
            adj.set_value(adj.get_value() + step)
            return True

        def show(self):
            while child := self.list.get_first_child():
                self.list.remove(child)
            text = self.entry.get_text().strip()
            found = search(self.rows, text) if text else self.rows
            grid, section = None, None
            sizes = Gtk.SizeGroup(mode=Gtk.SizeGroupMode.HORIZONTAL)
            if not found:
                self.list.append(Gtk.Label(label="Nothing matches. Try another word.", css_classes=["empty"]))
            for r in found:
                if grid is None or (not text and r["section"] != section):
                    section = r["section"]
                    self.list.append(Gtk.Label(label="Best matches first" if text else section, xalign=0, css_classes=["section"]))
                    grid = Gtk.Box(orientation=Gtk.Orientation.VERTICAL, css_classes=["table"])
                    self.list.append(grid)
                line = Gtk.Box(spacing=16, css_classes=["row"])
                caps = Gtk.Box(spacing=5, valign=Gtk.Align.CENTER)
                parts = r["keys"].split(" + ") if r["keys"] else []
                for n, part in enumerate(parts):
                    if n:
                        caps.append(Gtk.Label(label="+", css_classes=["plus"]))
                    caps.append(Gtk.Label(label=part, css_classes=["cap"]))
                sizes.add_widget(caps)
                line.append(caps)
                line.append(Gtk.Label(label=r["desc"], xalign=0, hexpand=True, wrap=True, wrap_mode=Pango.WrapMode.WORD_CHAR))
                if text:
                    line.append(Gtk.Label(label=r["section"], css_classes=["tag"]))
                grid.append(line)
            GLib.idle_add(lambda: self.scroll.get_vadjustment().set_value(0) and False)

    App().run(None)


if __name__ == "__main__":
    if sys.argv[1:2] == ["--search"]:
        for r in search(load(), " ".join(sys.argv[2:])):
            print(f"{r['keys']:<32} {r['desc']}  [{r['section']}]")
    else:
        main()
