#!/usr/bin/python3
"""Writes ui.json and info.plist into workflow/."""
import json, os, plistlib
os.chdir(os.path.join(os.path.dirname(os.path.abspath(__file__)), "workflow"))

def run(*args, busy="Applying…"):
    script = {"type": "script", "src": "panel", "args": list(args), "async": True}
    if busy is None:
        return script
    return [{"type": "json", "src": {"update": {"ids": {"status": {"text": busy, "colour": "secondaryLabelColor"}}}}}, script]

def button(text, action, width, id=None):
    b = {"type": "button", "text": text, "constraints": {"size": {"width": width}},
         "events": [{"triggers": "actioned", "action": action}]}
    if id: b["id"] = id
    return b

def label(text, size=12, colour="secondaryLabelColor", width=None, id=None, align=None, weight=None):
    l = {"type": "label", "text": text, "colour": colour, "font": {"size": size}}
    if weight: l["font"]["weight"] = weight
    if width: l["constraints"] = {"size": {"width": width}}
    if id: l["id"] = id
    if align: l["textalign"] = align
    return l

def filler(width):
    # Rows are centred, so each is padded to the same width to line up on the left.
    return label("", width=width)

def row(*c, spacing=8):
    return {"type": "view", "layout": "inline", "spacing": spacing, "components": list(c)}

def column(*c, spacing=8, **extra):
    return dict({"type": "view", "layout": "inline", "direction": "vertical", "spacing": spacing, "components": list(c)}, **extra)

def card(r, *c):
    return column(*c, spacing=10, padding=12, background="card", cornerradius=10,
                  constraints={"grid": {"row": r, "col": 0, "colweight": 1.0}})

BANDS = ["Clear Bass", "400 Hz", "1 kHz", "2.5 kHz", "6.3 kHz", "16 kHz"]
PRESETS = [("off", "Off"), ("bright", "Bright"), ("excited", "Excited"), ("mellow", "Mellow"), ("relaxed", "Relaxed"),
           ("vocal", "Vocal"), ("treble", "Treble Boost"), ("bass", "Bass Boost"), ("speech", "Speech"),
           ("manual", "Manual"), ("custom1", "Custom 1"), ("custom2", "Custom 2")]
keys = [("⌘1", run("set", "mode", "nc")), ("⌘2", run("set", "mode", "ambient")), ("⌘3", run("set", "mode", "off")),
        ("⌘S", run("toggle", "chat")), ("⌘D", run("toggle", "dsee")), ("⌘↩", run("apply", busy="Sending EQ…")),
        ("⌘R", run("read", busy="Reading…"))]
W = 96
ui = {
    "bundleid": "com.ali.xm5.ui", "log": {"level": "info", "internal": True},
    "colours": {"card": "#8080801A", "field": "#8080802E"},
    "window": {"title": "XM5", "movablebybackground": True, "size": {"width": 700, "height": 470}, "padding": 0, "root": {
        "id": "root", "type": "view", "layout": "flex", "padding": 14, "background": "windowBackgroundColor",
        "rows": 4, "cols": 1, "spacing": 10,
        "events": [{"triggers": "launched", "action": run("read", busy=None)}],
        "shortcuts": [{"shortcut": k, "action": a} for k, a in keys],
        "components": [
            dict(row(label("WH-1000XM5", 20, "labelColor", 320, weight="semibold"),
                     label("", 14, width=320, id="info", align="right")),
                 constraints={"grid": {"row": 0, "col": 0}}),
            card(1,
                 row(label("Noise control", width=100),
                     button("Noise cancelling", run("set", "mode", "nc"), 160, "m_nc"),
                     button("Ambient", run("set", "mode", "ambient"), 120, "m_ambient"),
                     button("Off", run("set", "mode", "off"), 90, "m_off"), filler(114)),
                 row(label("Ambient level", width=100),
                     *[button(t, run("set", "level", str(n)), 90, "l_%d" % n) for n, t in ((5, "Low"), (12, "Medium"), (20, "High"))],
                     button("Focus on voice", run("toggle", "voice"), 170, "s_voice"), filler(36)),
                 row(label("Extras", width=100),
                     button("Speak-to-Chat", run("toggle", "chat"), 170, "s_chat"),
                     button("DSEE Extreme", run("toggle", "dsee"), 170, "s_dsee"), filler(152))),
            card(2,
                 row(label("EQ preset", width=100),
                     {"id": "preset", "type": "picker", "selected": "off", "constraints": {"size": {"width": 130}},
                      "items": [{"text": t, "value": v} for v, t in PRESETS],
                      "events": [{"triggers": "changed", "action": run("set", "preset", "{value:self.selected.value}")}]},
                     button("Load suggested EQ", run("suggest", busy=None), 160),
                     button("Apply EQ  ⌘↩", run("apply", busy="Sending EQ…"), 130), filler(64)),
                 row(*[column(label(b, 11, width=W, align="center"),
                              button("+", run("band", str(i), "1", busy=None), W),
                              label("0", 18, "labelColor", W, "b_%d" % i, "center"),
                              button("−", run("band", str(i), "-1", busy=None), W), spacing=4)
                       for i, b in enumerate(BANDS)])),
            dict(column(label("Reading…", 12, width=660, id="status"),
                        label("⌘1 / ⌘2 / ⌘3 noise control   ⌘S Speak-to-Chat   ⌘D DSEE   ⌘R refresh", 11, "tertiaryLabelColor", 660), spacing=3),
                 constraints={"grid": {"row": 3, "col": 0}}),
        ]}}}
json.dump(ui, open("xm5.alfredui/ui.json", "w"), ensure_ascii=False, indent=1)

KW, EXT, UI = ("A5D00001-5A11-4C0D-9E01-0000000000%02d" % i for i in (1, 2, 3))
link = [{"destinationuid": UI, "modifiers": 0, "modifiersubtext": "", "vitoclose": False}]
plistlib.dump({
    "bundleid": "com.ali.xm5", "category": "Tools", "createdby": "Ali", "name": "XM5", "version": "1.0", "disabled": False,
    "description": "Noise control, EQ and extras for the Sony WH-1000XM5", "webaddress": "",
    "readme": "Type xm5. Talks to the headphones over Bluetooth only while a setting is read or changed.\n"
              "Sony protocol from aecca/sound-connect (MIT), Gadgetbridge and SonyHeadphonesClient.",
    "connections": {KW: link, EXT: link},
    "objects": [
        {"type": "alfred.workflow.input.keyword", "uid": KW, "version": 1, "config": {
            "argumenttype": 2, "keyword": "xm5", "text": "XM5", "subtext": "Noise control, EQ and extras", "withspace": False}},
        {"type": "alfred.workflow.trigger.external", "uid": EXT, "version": 1, "config": {
            "availableviaurlhandler": False, "triggerid": "panel"}},
        {"type": "alfred.workflow.userinterface.alfredui", "uid": UI, "version": 1, "config": {
            "launchmode": 0, "path": "xm5.alfredui", "stackview": False}}],
    "uidata": {KW: {"xpos": 30, "ypos": 20}, EXT: {"xpos": 30, "ypos": 140}, UI: {"xpos": 230, "ypos": 80}},
    "userconfigurationconfig": [], "variables": {}}, open("info.plist", "wb"))
