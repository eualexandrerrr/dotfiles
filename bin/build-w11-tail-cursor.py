#!/usr/bin/env python3
import os
import shutil
import struct
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parent.parent
SOURCE = ROOT / "vendor/w11-tail-cursor/light"
THEME = ROOT / "plasma/.icons/W11-Tail-Cursor-light"
NOMINAL = 24

NAMES = {
    "arrow.cur": "left_ptr default arrow top_left_arrow right_ptr center_ptr draft_large draft_small "
    "context-menu copy alias dnd-copy dnd-move dnd-link dnd-ask dnd-none link wayland-cursor "
    "1081e37283d90000800003c07f3ef6bf 3085a0e285430894940527032f8b26df "
    "6407b0e94181790501fd1e167b474872 640fb0e74195791501fd1ed57b41487f "
    "a2a266d0498c3104214a47bd64ab0fc8 b66166c04f8c3109214a4fbd64a50fc8",
    "hand.cur": "pointer pointing_hand hand hand1 hand2 e29285e634086352946a0e7090d73106 "
    "9d800788f1b08800ae810202380a0822",
    "help.cur": "help question_arrow whats_this left_ptr_help dnd-help "
    "5c6cd98b3f3ebcb1f9c7f1c204630408 d9ce0ab605698f320427677b458ad60b",
    "ibeam.cur": "text xterm ibeam vertical-text",
    "crosshair.cur": "crosshair cross tcross diamond_cross cell plus color-picker target zoom-in zoom-out",
    "no.cur": "not-allowed no-drop forbidden circle crossed_circle dnd-no-drop pirate x-cursor X_cursor "
    "03b6e0fcb3499374a867c041f52298f0",
    "nwpen.cur": "pencil draft",
    "person.cur": "person",
    "pin.cur": "pin",
    "sizeall.cur": "size_all all-scroll fleur move grab grabbing openhand closedhand "
    "4498f0e0c1937ffe01fd06f973665830 9081237383d90e509aa00f00170e968f "
    "fcf21c00b30f7e3f83fe0dfd12e71cff",
    "sizenesw.cur": "size_bdiag nesw-resize ne-resize sw-resize top_right_corner bottom_left_corner "
    "ll_angle ur_angle fd_double_arrow fcf1c3c7cd4491d801f1e1c78f100000",
    "sizenwse.cur": "size_fdiag nwse-resize nw-resize se-resize top_left_corner bottom_right_corner "
    "ul_angle lr_angle bd_double_arrow c7088f0f3e6c8088236ef8e1e3e70000",
    "sizens.cur": "size_ver ns-resize n-resize s-resize row-resize top_side bottom_side split_v "
    "v_double_arrow sb_v_double_arrow double_arrow down-arrow sb_down_arrow "
    "00008160000006810000408080010102 2870a09082c103050810ffdffffe0204",
    "sizewe.cur": "size_hor ew-resize e-resize w-resize col-resize left_side right_side split_h "
    "h_double_arrow sb_h_double_arrow left-arrow right-arrow sb_left_arrow sb_right_arrow "
    "028006030e0e7ebffc7f7070c0600140 14fef782d02440884392942c11205230",
    "uparrow.cur": "up-arrow up_arrow sb_up_arrow",
    "appstarting.ani": "progress left_ptr_watch half-busy "
    "00000000000000020006000e7e9ffc3f 08e8e1c95fe2fc01f976f1e063a24ccd "
    "3ecb610c1bf2410f44200f48c40d3599",
    "wait.ani": "wait watch",
}


def decode(data):
    width, _, _, _, xhot, yhot, _, offset = struct.unpack_from("<BBBBHHII", data, 6)
    header, w, h, _, bits, compression = struct.unpack_from("<IiiHHI", data, offset)
    h //= 2
    if bits != 32 or compression:
        sys.exit(f"formato inesperado: {bits} bits, compressao {compression}")
    start = offset + header
    pixels = bytearray()
    for row in range(h - 1, -1, -1):
        for b, g, r, a in struct.iter_unpack("<4B", data[start + row * w * 4 : start + (row + 1) * w * 4]):
            pixels += bytes(((b * a + 127) // 255, (g * a + 127) // 255, (r * a + 127) // 255, a))
    return w, h, xhot, yhot, bytes(pixels)


def chunks(data, position, end):
    while position + 8 <= end:
        tag, size = struct.unpack_from("<4sI", data, position)
        body = position + 8
        if tag in (b"LIST", b"RIFF"):
            yield from chunks(data, body + 4, body + size)
        else:
            yield tag, data[body : body + size]
        position = body + size + (size & 1)


def frames(path):
    data = path.read_bytes()
    if path.suffix == ".cur":
        return [(decode(data), 0)]
    icons, rates, sequence, header = [], None, None, None
    for tag, body in chunks(data, 0, len(data)):
        if tag == b"anih":
            header = struct.unpack("<9I", body[:36])
        elif tag == b"rate":
            rates = struct.unpack(f"<{len(body) // 4}I", body)
        elif tag == b"seq ":
            sequence = struct.unpack(f"<{len(body) // 4}I", body)
        elif tag == b"icon":
            icons.append(decode(body))
    steps = sequence or range(header[2])
    return [
        (icons[icon], round((rates[step] if rates else header[7]) * 1000 / 60))
        for step, icon in enumerate(steps)
    ]


def encode(images):
    head = struct.pack("<4sIII", b"Xcur", 16, 0x10000, len(images))
    position = 16 + 12 * len(images)
    toc, body = b"", b""
    for (w, h, xhot, yhot, pixels), delay in images:
        toc += struct.pack("<III", 0xFFFD0002, NOMINAL, position + len(body))
        body += struct.pack("<9I", 36, 0xFFFD0002, NOMINAL, 1, w, h, xhot, yhot, delay) + pixels
    return head + toc + body


target = THEME / "cursors"
if target.exists():
    shutil.rmtree(target)
target.mkdir(parents=True)
for source, names in NAMES.items():
    first, *aliases = names.split()
    (target / first).write_bytes(encode(frames(SOURCE / source)))
    for alias in aliases:
        os.symlink(first, target / alias)
(THEME / "index.theme").write_text(
    "[Icon Theme]\n"
    "Name=Windows 11 Tail Cursor Concept (light)\n"
    "Comment=By jepriCreations, https://www.deviantart.com/jepricreations\n"
    "Inherits=breeze_cursors\n"
)
