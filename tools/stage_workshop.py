"""Stage ZeD Multi-Slot for the Workshop (Nov 16 2026).

usage: python -I tools/stage_workshop.py [new ZeD-GUI item id, to fill ZEDGUI_LINK in the page]

What it does:
  1. copies the mod (42/ and common/, plus ADDON_GUIDE.md and LICENSE.txt into 42/) to
     %USERPROFILE%/Zomboid/Workshop/ZeD-MultiSlot/Contents/mods/ZeD-MultiSlot/ (the old staged copy is replaced;
     nothing else in Zomboid/Workshop is touched);
  2. writes workshop.txt beside it: the title, the page text from workshop/description.bbcode, the tags and the
     visibility, keeping the item id once Steam has given one (a new upload without it would make a second item);
  3. copies workshop/preview.png beside it (the listing picture).

Item 3841153250, created Nov 16 2026 by SteamCMD (public). Gallery pictures (tools/make_gallery.py) go up by hand on the item's "Add/edit images" page. Later updates: SteamCMD with publishedfileid 3841153250 (keep
it, or a second item is made), or the game: main menu, Workshop, pick ZeD-MultiSlot, Upload. The Steam app must be
online. After the upload, delete Contents/ (workshop.txt, with its new id, and preview.png stay).

Steam's description limit is 8,000 characters, and the game adds a "Workshop ID" and a "Mod ID" line (about 50
characters for this mod), so the page text must stay under about 7,900.
"""
import os
import sys
import shutil

TITLE = "ZeD-GUI: Multi-Slot"               # the mod's name= in 42/mod.info (ZeD.UI: ZeDUI/tools/modicon/README.md); 1.0, no [BETA]
FOLDER = "ZeD-MultiSlot"
TAGS = "Build 42;Interface;QoL"               # WIP dropped at 1.0 (Nov 29 2026)
LIMIT = 7900

HERE = os.path.dirname(os.path.abspath(__file__))
REPO = os.path.dirname(HERE)
WORKSHOP = os.path.join(os.path.expanduser("~"), "Zomboid", "Workshop", FOLDER)
# The page text is workshop/description.bbcode, this repo's own (Nov 30 2026: Hermit's final 1.0 text, given to the
# Multi-Slot session, which owns the add-on). ZeD.UI's addons/multislot_description_1.0.bbcode was the draft.


def keep(key, default):
    p = os.path.join(WORKSHOP, "workshop.txt")
    if not os.path.isfile(p):
        return default
    for line in open(p, encoding="utf8"):
        if line.startswith(key + "="):
            return line.strip()[len(key) + 1:]
    return default


def main():
    item = keep("id", None)
    # Visibility is never set here (Nov 30 2026): the item is Hidden until release day, on Hermit's word, and goes
    # public at ZeD.UI's release step (ZeDUI/tools/release/release_1_0.py). Restaging keeps what workshop.txt says.
    visibility = keep("visibility", "private")
    contents = os.path.join(WORKSHOP, "Contents")
    if os.path.isdir(contents):
        shutil.rmtree(contents)                       # only the staging copy this tool made
    dest = os.path.join(contents, "mods", FOLDER)
    shutil.copytree(os.path.join(REPO, "42"), os.path.join(dest, "42"))
    shutil.copytree(os.path.join(REPO, "common"), os.path.join(dest, "common"))
    for f in ("ADDON_GUIDE.md", "LICENSE.txt"):
        shutil.copy2(os.path.join(REPO, f), os.path.join(dest, "42", f))
    n = sum(len(f) for _, _, f in os.walk(dest))
    size = sum(os.path.getsize(os.path.join(p, x)) for p, _, f in os.walk(dest) for x in f)
    print("STAGED %d files, %.2f MB -> %s" % (n, size / 1e6, dest))

    copy = os.path.join(REPO, "workshop", "description.bbcode")
    desc = open(copy, encoding="utf8").read().replace("\r\n", "\n").strip()
    # 1.0 (Nov 29 2026): ZeD-GUI 1.0 is a NEW Workshop item, so the page says ZEDGUI_LINK until it exists. All three
    # (ZeD-GUI, Loadouts, this update) go up together on Hermit's go: stage again then with the new item's id.
    if "ZEDGUI_LINK" in desc:
        if len(sys.argv) > 1 and sys.argv[1].isdigit():
            desc = desc.replace("ZEDGUI_LINK", "https://steamcommunity.com/sharedfiles/filedetails/?id=" + sys.argv[1])
        else:
            print("NOT READY TO UPLOAD: the page still says ZEDGUI_LINK. Stage again with the new ZeD-GUI item's id:"
                  " python -I tools/stage_workshop.py <id>")
    if len(desc) > LIMIT:
        raise SystemExit("STOP: the page text is %d characters, over %d" % (len(desc), LIMIT))
    rows = ["version=1"] + (["id=" + item] if item else []) + ["title=" + TITLE]
    rows += ["description=" + line for line in desc.split("\n")]
    rows += ["tags=" + TAGS, "visibility=" + visibility]
    open(os.path.join(WORKSHOP, "workshop.txt"), "w", encoding="utf8", newline="\n").write("\n".join(rows) + "\n")
    shutil.copy2(os.path.join(REPO, "workshop", "preview.png"), os.path.join(WORKSHOP, "preview.png"))
    print("workshop.txt: item %s, %s, page text %d characters" % (item or "new", visibility, len(desc)))


if __name__ == "__main__":
    main()
