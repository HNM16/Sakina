#!/usr/bin/env python3
"""Makes SakinaIcons.ttf and lib/src/ui/icons.dart from the prototype's drawings.

    pip install fonttools
    python3 apps/mobile/assets/icons/build.py

The drawings are docs/design/app/icons/*.svg: Material Symbols Rounded by Google,
Apache License 2.0 (the LICENSE beside this file). The font holds the ones named
below and no other. Nothing in this folder but the font goes into the app.

A code point is never given to another drawing: add new ones at the end.
"""
import re
import sys
from pathlib import Path

from fontTools.fontBuilder import FontBuilder
from fontTools.pens.cu2quPen import Cu2QuPen
from fontTools.pens.transformPen import TransformPen
from fontTools.pens.ttGlyphPen import TTGlyphPen
from fontTools.svgLib.path import parse_path

HERE = Path(__file__).resolve().parent
APP = HERE.parent.parent
DRAWINGS = APP.parent.parent / "docs/design/app/icons"
FIRST = 0xE000
EM = 960

# (the name in the app, the drawing, what it is for)
ICONS = [
    ("archive", "archive", None),
    ("unarchive", "unarchive", None),
    ("search", "search", None),
    ("newChat", "edit_square", None),
    ("attach", "attach_file", None),
    ("mic", "mic", None),
    ("stop", "stop-fill", None),
    ("play", "play_arrow-fill", None),
    ("pause", "pause-fill", None),
    ("send", "send-fill", None),
    ("reply", "reply", None),
    ("copy", "content_copy", None),
    ("forward", "forward", None),
    ("edit", "edit", None),
    ("delete", "delete", None),
    ("flag", "flag", "A report."),
    ("pin", "keep", None),
    ("unpin", "keep_off", None),
    ("mute", "notifications_off", None),
    ("unmute", "notifications", None),
    ("read", "mark_chat_read", "Mark as read."),
    ("pick", "select_all", "Choose several."),
    ("leave", "logout", "Leave a group, sign out."),
    ("camera", "photo_camera", None),
    ("photos", "photo_library", "The photos of the phone."),
    ("file", "description", None),
    ("video", "movie", None),
    ("qr", "qr_code", None),
    ("scan", "qr_code_scanner", None),
    ("more", "more_vert", None),
    ("close", "close", None),
    ("back", "arrow_back", "Back on Android. See [backApple]."),
    ("down", "keyboard_arrow_down", None),
    ("person", "person", None),
    ("people", "group", None),
    ("channel", "campaign", None),
    ("add", "add", None),
    ("data", "data_usage", None),
    ("storage", "storage", None),
    ("alerts", "notifications", None),
    ("shield", "lock", "Privacy. The design draws it as a lock."),
    ("devices", "devices", None),
    ("look", "text_fields", "The size of words, day and night."),
    ("language", "language", None),
    ("info", "info", None),
    ("offline", "cloud_off", None),
    ("waiting", "schedule", None),
    ("sent", "check", None),
    ("readTicks", "done_all", None),
    ("failed", "error-fill", None),
    ("download", "download", None),
    ("block", "block", None),
    ("minus", "remove", None),
    ("plus", "add", None),
    ("backApple", "arrow_back_ios_new", "Back on an iPhone."),
    ("onward", "chevron_right", "A row that opens a page, on an iPhone."),
    ("chats", "chat_bubble", "The tab, and the same one when it is open."),
    ("chatsOpen", "chat_bubble-fill", None),
    ("profile", "account_circle", "The tab, and the same one when it is open."),
    ("profileOpen", "account_circle-fill", None),
    ("nobody", "person_off", "The face of somebody whose account is gone."),
    ("photo", "photo", "One photo, before a line of the list."),
    ("pinned", "keep-fill", "The mark of a chat that is kept at the top."),
    ("recording", "mic-fill", "While it records."),
    ("newGroup", "group_add", None),
    ("newPerson", "person_add", None),
    ("share", "share", None),
    ("show", "visibility", None),
    ("link", "link", None),
    ("moreApple", "more_horiz", "[more] on an iPhone."),
    ("again", "refresh", "Try once more."),
    ("larger", "zoom_in", "Enlarge a photo, and back to all of it."),
    ("whole", "fullscreen_exit", None),
    ("bring", "arrow_downward", "A photo or a file that is not on the phone yet."),
]


def outline(name):
    svg = (DRAWINGS / f"{name}.svg").read_text()
    path = re.search(r'<path d="([^"]+)"', svg).group(1)
    pen = TTGlyphPen(None)
    # In the drawing y goes down from -960 to 0, in a font it goes up.
    parse_path(path, TransformPen(Cu2QuPen(pen, max_err=0.5), (1, 0, 0, -1, 0, 0)))
    return pen.glyph()


def main():
    order, glyphs, places = [".notdef"], {".notdef": TTGlyphPen(None).glyph()}, {}
    codes = {}
    for name, drawing, _ in ICONS:
        if drawing not in places:
            places[drawing] = FIRST + len(places)
            glyph = drawing.replace("-", "_")
            order.append(glyph)
            glyphs[glyph] = outline(drawing)
        codes[name] = places[drawing]

    font = FontBuilder(EM, isTTF=True)
    font.setupGlyphOrder(order)
    font.setupCharacterMap({code: d.replace("-", "_") for d, code in places.items()})
    font.setupGlyf(glyphs)
    table = font.font["glyf"]
    font.setupHorizontalMetrics(
        {g: (EM, getattr(table[g], "xMin", 0) or 0) for g in order}
    )
    font.setupHorizontalHeader(ascent=EM, descent=0)
    font.setupNameTable(
        {
            "familyName": "Sakina Icons",
            "styleName": "Regular",
            "licenseDescription": "Material Symbols Rounded by Google, Apache License 2.0",
            "licenseInfoURL": "https://www.apache.org/licenses/LICENSE-2.0",
        }
    )
    font.setupOS2(sTypoAscender=EM, sTypoDescender=0, sTypoLineGap=0,
                  usWinAscent=EM, usWinDescent=0)
    font.setupPost(keepGlyphNames=False)
    font.font["head"].created = font.font["head"].modified = 0
    font.font.recalcTimestamp = False
    font.save(HERE / "SakinaIcons.ttf")

    lines = []
    for name, drawing, words in ICONS:
        if words:
            lines.append(f"\n  /// {words}")
        lines.append(
            f"  static const IconData {name} = IconData(0x{codes[name]:X}, fontFamily: _font);"
        )
    (APP / "lib/src/ui/icons.dart").write_text(
        "import 'package:flutter/widgets.dart';\n\n"
        "/// The icons of the app, drawn as in the approved design.\n"
        "///\n"
        "/// They are Material Symbols Rounded by Google (Apache License 2.0), in a font of\n"
        "/// only these. Made by assets/icons/build.py: add a line there, not here.\n"
        "abstract final class SakinaIcons {\n"
        "  static const _font = 'Sakina Icons';\n"
        + "\n".join(lines)
        + "\n}\n"
    )
    print(f"{len(places)} drawings, {(HERE / 'SakinaIcons.ttf').stat().st_size} bytes")


if __name__ == "__main__":
    sys.exit(main())
