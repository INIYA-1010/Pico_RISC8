#!/usr/bin/env python3
"""Post-route DEF cleanup for residual SCL 10.2.1 M2 pin-entry notches."""

import sys
from pathlib import Path

PATCH_RULES = [
    ("- opt_drv_54_s2n_2 ", "metal2 ( 1597050 1783400 0 ) ( * 1916600 )", "metal2 ( 1597050 1782400 0 ) ( * 1916600 )"),
    ("- rstdrv_n4_5 ", "metal2 ( 957450 1783400 0 ) ( * 1912900 )", "metal2 ( 957450 1782400 0 ) ( * 1912900 )"),
]


def patch_def(def_path: Path) -> int:
    lines = def_path.read_text().splitlines(keepends=True)
    current_net = ""
    edits = 0
    for idx, line in enumerate(lines):
        stripped = line.lstrip()
        if stripped.startswith("- "):
            current_net = stripped
        for net_prefix, old_seg, new_seg in PATCH_RULES:
            if current_net.startswith(net_prefix) and old_seg in line:
                lines[idx] = line.replace(old_seg, new_seg, 1)
                edits += 1

    if edits:
        def_path.write_text("".join(lines))
    print(f"[fix_via_poly_drc] Applied {edits} M2 notch fix(es) in {def_path}")
    return 0


if __name__ == "__main__":
    if len(sys.argv) != 2:
        sys.exit(f"Usage: {sys.argv[0]} <routed.def>")
    sys.exit(patch_def(Path(sys.argv[1])))
