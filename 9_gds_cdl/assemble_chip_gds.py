#!/usr/bin/env python3
"""
assemble_chip_gds.py -- KLayout batch script for PicoRISC-8 (Silicon ID: OS0356)
Assembles 5x5 mm full-chip GDS:
  - Top cell: OS0356 (5000.0 x 5000.0 um, origin (0, 0), 0.005 um grid compliant)
  - Padframe: SCL 0.8um CP8D frame5mmx5mm (44 signal I/O + 4 PVDD01 + 4 PVSS01)
  - Core:     pico_risc8 unclipped centered in 5x5 mm frame (dynamic dx_um, dy_um)
  - Power:    4 M2-safe straps on West/East PVDD01 & PVSS01 in followpin-free Y gaps
  - ID Block: 9_gds_cdl/OS0356.gds if present, else DRC-clean OS0356_BLOCK_SLOT marker
"""
import os
import re
import pya

PROJ_DIR = "/labroot/OpenLane/Pico_RISC8"
PADFRAME_GDS = (
    "/home/echiphub/Desktop/PDKs/SCL_0.8_µm_PDK/SCL_CP8D_PDK_v1/"
    "PadFrame_cp8d/Padframe_database/pad_frame_gds/frame5mmx5mm.gds"
)
CORE_GDS = f"{PROJ_DIR}/9_gds_cdl/pico_risc8.gds"
CORE_DEF = f"{PROJ_DIR}/7_routing/pico_risc8_rt.def"
SILICON_ID_GDS = f"{PROJ_DIR}/9_gds_cdl/OS0356.gds"
OUTPUT_GDS = f"{PROJ_DIR}/9_gds_cdl/OS0356_chip.gds"
TOP_NAME = "OS0356"
DBU = 0.001

# Bottom-left channel cleanly between PAD1 (x=420) & PAD2 (x=870.6) below South M1 bus (y>=420)
SILICON_ID_X_UM = 520.0
SILICON_ID_Y_UM = 330.0


def parse_def_pins(def_path):
    """Extract exact (layer, x_um, y_um) for all 44 signal pins from DEF PINS section."""
    txt = open(def_path).read()
    pins_blk = re.search(r"PINS\s+\d+\s*;(.*?)END PINS", txt, re.S).group(1)
    out = {}
    pat = re.compile(
        r"-\s+(\S+)\s+\+\s+NET\s+\S+.*?\+\s+LAYER\s+(metal[12]).*?"
        r"\+\s+(?:FIXED|PLACED)\s+\(\s*(-?\d+)\s+(-?\d+)\s*\)",
        re.S,
    )
    for m in pat.finditer(pins_blk):
        name, lyr, x_dbu, y_dbu = m.group(1), m.group(2), int(m.group(3)), int(m.group(4))
        if name in ("VDD", "GROUND"):
            continue
        out[name] = ("m1" if lyr == "metal1" else "m2", x_dbu * DBU, y_dbu * DBU)
    if len(out) != 44:
        raise RuntimeError(f"Expected 44 core signal pins in DEF, found {len(out)}")
    return out


def parse_def_rings(def_path):
    rings = {"VDD": {"x": [], "y": []}, "GROUND": {"x": [], "y": []}}
    txt = open(def_path).read()
    sn = re.search(r"SPECIALNETS\s+\d+\s*;(.*?)END SPECIALNETS", txt, re.S).group(1)
    for net in ("VDD", "GROUND"):
        m = re.search(rf"-\s+{net}\b.*?(?=\n\s*-|\Z)", sn, re.S)
        for line in m.group(0).splitlines():
            if "SHAPE RING" in line:
                for x, y in re.findall(r"\(\s*(-?\d+)\s+(-?\d+)\s*\)", line):
                    rings[net]["x"].append(int(x) * DBU)
                    rings[net]["y"].append(int(y) * DBU)
    return rings


def _dbu(v_um):
    # Snap strictly to 0.005 um (5 DBU) manufacturing grid
    val = int(round(v_um / DBU))
    return int(round(val / 5.0)) * 5


core_pins = parse_def_pins(CORE_DEF)
rings_um = parse_def_rings(CORE_DEF)

frame_probe = pya.Layout()
frame_probe.dbu = DBU
frame_probe.read(PADFRAME_GDS)
ft = frame_probe.top_cell()
frame_w_um = ft.bbox().width() * DBU
frame_h_um = ft.bbox().height() * DBU

core_probe = pya.Layout()
core_probe.dbu = DBU
core_probe.read(CORE_GDS)
ct = core_probe.top_cell()
core_w_um = ct.bbox().width() * DBU
core_h_um = ct.bbox().height() * DBU

dx_um = round((frame_w_um - core_w_um) / 2.0, 3)  # 1226.000
dy_um = round((frame_h_um - core_h_um) / 2.0, 3)  # 1214.000

chip_layout = pya.Layout()
chip_layout.dbu = DBU
chip_layout.read(PADFRAME_GDS)
top_cell = chip_layout.create_cell(TOP_NAME)
frame_cell = chip_layout.cell("frame5mmx5mm")
top_cell.insert(pya.CellInstArray(frame_cell.cell_index(), pya.Trans(0, 0)))

# Copy unclipped pico_risc8 core cell into pico_risc8_core
temp_core = pya.Layout()
temp_core.dbu = DBU
temp_core.read(CORE_GDS)
temp_top = temp_core.top_cell()

core_cell = chip_layout.create_cell("pico_risc8_core")
for layer_idx in temp_core.layer_indices():
    li = temp_core.get_info(layer_idx)
    t_lyr = chip_layout.layer(li)
    core_cell.shapes(t_lyr).insert(pya.Region(temp_top.begin_shapes_rec(layer_idx)))

PIN_TEXT_SIZE_DBU = _dbu(5.0)
for layer_idx in temp_core.layer_indices():
    li = temp_core.get_info(layer_idx)
    if (li.layer, li.datatype) not in ((8, 7), (10, 7)):
        continue
    t_lyr = chip_layout.layer(li)
    for sh in temp_top.shapes(layer_idx).each():
        if sh.is_text() and sh.text.string in ("VDD", "GROUND"):
            nt = pya.Text(sh.text.string, pya.Trans(_dbu(sh.text.x * DBU), _dbu(sh.text.y * DBU)))
            nt.size = PIN_TEXT_SIZE_DBU
            core_cell.shapes(t_lyr).insert(nt)

top_cell.insert(
    pya.CellInstArray(core_cell.cell_index(), pya.Trans(pya.Point(_dbu(dx_um), _dbu(dy_um))))
)

m1_layer = chip_layout.layer(8, 0)
via_layer = chip_layout.layer(9, 0)
m2_layer = chip_layout.layer(10, 0)
m2_lbl_lyr = chip_layout.layer(10, 7)


def add_box(layer, x0, y0, x1, y1):
    top_cell.shapes(layer).insert(
        pya.Box(_dbu(min(x0, x1)), _dbu(min(y0, y1)), _dbu(max(x0, x1)), _dbu(max(y0, y1)))
    )


def add_via(x, y):
    add_box(via_layer, x - 0.75, y - 0.75, x + 0.75, y + 0.75)
    add_box(m1_layer, x - 1.25, y - 1.25, x + 1.25, y + 1.25)
    add_box(m2_layer, x - 1.25, y - 1.25, x + 1.25, y + 1.25)


def add_wire_seg(layer, x0, y0, x1, y1, width):
    hw = width / 2.0
    if abs(y1 - y0) < 1e-6:
        add_box(layer, min(x0, x1) - hw, y0 - hw, max(x0, x1) + hw, y0 + hw)
    elif abs(x1 - x0) < 1e-6:
        add_box(layer, x0 - hw, min(y0, y1) - hw, x0 + hw, max(y0, y1) + hw)
    else:
        raise ValueError(f"Non-Manhattan segment: ({x0},{y0}) -> ({x1},{y1})")


def route_segments(waypoints):
    prev_base = None
    for idx in range(len(waypoints) - 1):
        x0, y0, lyr = waypoints[idx]
        x1, y1, _ = waypoints[idx + 1]
        base = "m1" if lyr == "m1" else "m2"
        if prev_base is not None and prev_base != base:
            add_via(x0, y0)
        if lyr == "m1":
            add_wire_seg(m1_layer, x0, y0, x1, y1, 1.7)
        elif lyr == "m2_core":
            add_wire_seg(m2_layer, x0, y0, x1, y1, 2.0)
        else:
            add_wire_seg(m2_layer, x0, y0, x1, y1, 2.4)
        prev_base = base


# ---------------------------------------------------------------------------
# 44 Signal Pad Mappings matching OS0356_chip.cdl & frame5mmx5mm exactly
# ---------------------------------------------------------------------------
west_pads = [
    ("inst_in[5]", 520.6),   # PAD44
    ("inst_in[4]", 770.0),   # PAD43
    ("inst_in[3]", 1220.6),  # PAD42
    ("inst_in[2]", 1470.0),  # PAD41
    ("inst_in[1]", 2270.6),  # PAD40
    ("inst_in[0]", 2520.0),  # PAD39
    ("ext_rom_en", 2970.6),  # PAD38
    ("step_btn",   3570.0),  # PAD37
    ("mode_slow",  4020.6),  # PAD36
    ("rst_n",      4270.0),  # PAD35
    ("clk",        4720.6),  # PAD34
]

east_pads = [
    ("gpio_out[0]", 520.6),   # PAD12
    ("gpio_out[1]", 770.0),   # PAD13
    ("gpio_out[2]", 1220.6),  # PAD14
    ("gpio_out[3]", 1470.0),  # PAD15
    ("seg_out[0]",  2270.6),  # PAD16
    ("seg_out[1]",  2520.0),  # PAD17
    ("seg_out[2]",  2970.6),  # PAD18
    ("seg_out[3]",  3570.0),  # PAD19
    ("seg_out[4]",  4020.6),  # PAD20
    ("seg_out[5]",  4270.0),  # PAD21
    ("seg_out[6]",  4720.6),  # PAD22
]

south_pads = [
    ("inst_in[6]",  420.0),   # PAD1
    ("inst_in[7]",  870.6),   # PAD2
    ("inst_in[8]",  1120.0),  # PAD3
    ("inst_in[9]",  1570.6),  # PAD4
    ("inst_in[10]", 2170.0),  # PAD5
    ("inst_in[11]", 2620.6),  # PAD6
    ("gpio_in[0]",  2870.0),  # PAD7
    ("gpio_in[1]",  3670.6),  # PAD8
    ("gpio_in[2]",  3920.0),  # PAD9
    ("gpio_in[3]",  4370.6),  # PAD10
    ("flag_z",      4620.0),  # PAD11
]

north_pads = [
    ("pc_addr[0]",  420.0),   # PAD33
    ("pc_addr[1]",  870.6),   # PAD32
    ("pc_addr[2]",  1120.0),  # PAD31
    ("pc_addr[3]",  1570.6),  # PAD30
    ("pc_addr[4]",  2170.0),  # PAD29
    ("pc_addr[5]",  2620.6),  # PAD28
    ("flag_c",      2870.0),  # PAD27
    ("gpio_out[4]", 3670.6),  # PAD26
    ("gpio_out[5]", 3920.0),  # PAD25
    ("gpio_out[6]", 4370.6),  # PAD24
    ("gpio_out[7]", 4620.0),  # PAD23
]

PIN_ROUTES = []

# West (11): M1 out from core (1226.85) -> unique M2 track vx=[520..620] -> M1 to 314/330 -> M2 to 303.4
# Note: PAD34 (y=4720.6) stays on M2 past PAD33's M1 rail down to y=4640.0; PAD39 (y=2520.0) jogs on M2 to y=2560.0 clear of core band [2460..2535]
for idx, (sig, py) in enumerate(west_pads):
    clyr, cx, cy = core_pins[sig]
    x0, y0 = cx + dx_um, cy + dy_um
    vx = 360.0 + idx * 12.0
    if py > 4660.0:
        wps = [(x0, y0, "m1"), (vx, y0, "m2"), (vx, 4640.0, "m1"), (330.0, 4640.0, "m2"), (330.0, py, "m2"), (303.4, py, None)]
    elif 2440.0 <= py <= 2550.0:
        wps = [(x0, y0, "m1"), (vx, y0, "m2"), (vx, 2560.0, "m1"), (330.0, 2560.0, "m2"), (330.0, py, "m2"), (303.4, py, None)]
    else:
        wps = [(x0, y0, "m1"), (vx, y0, "m2"), (vx, py, "m1"), (314.0, py, "m2"), (303.4, py, None)]
    PIN_ROUTES.append((sig, wps, (315.0, py), clyr))

# East (11): M1 out from core (3773.15) -> unique M2 track vx=[4380..4480] -> M1 to 4686/4670 -> M2 to 4696.6
# Note: PAD22 (y=4720.6) stays on M2 past PAD23's M1 rail down to y=4640.0; PAD17 (y=2520.0) jogs on M2 to y=2560.0 clear of core band [2460..2535]
for idx, (sig, py) in enumerate(east_pads):
    clyr, cx, cy = core_pins[sig]
    x0, y0 = cx + dx_um, cy + dy_um
    vx = 4520.0 + idx * 12.0
    if py > 4660.0:
        wps = [(x0, y0, "m1"), (vx, y0, "m2"), (vx, 4640.0, "m1"), (4670.0, 4640.0, "m2"), (4670.0, py, "m2"), (4696.6, py, None)]
    elif 2440.0 <= py <= 2550.0:
        wps = [(x0, y0, "m1"), (vx, y0, "m2"), (vx, 2560.0, "m1"), (4670.0, 2560.0, "m2"), (4670.0, py, "m2"), (4696.6, py, None)]
    else:
        wps = [(x0, y0, "m1"), (vx, y0, "m2"), (vx, py, "m1"), (4686.0, py, "m2"), (4696.6, py, None)]
    PIN_ROUTES.append((sig, wps, (4685.0, py), clyr))

# South (11): 2.0um M2 down from core -> staggered M1 escape hy=[540..420] -> M2 down to 303.4
for idx, (sig, px) in enumerate(south_pads):
    clyr, cx, cy = core_pins[sig]
    x0, y0 = cx + dx_um, cy + dy_um
    hy = 540.0 - idx * 12.0
    wps = [(x0, y0, "m2_core"), (x0, hy, "m1"), (px, hy, "m2"), (px, 303.4, None)]
    PIN_ROUTES.append((sig, wps, (px, 315.0), clyr))

# North (11): 2.0um M2 up from core -> staggered M1 escape hy=[4454..4574] -> M2 up to 4696.6
for idx, (sig, px) in enumerate(north_pads):
    clyr, cx, cy = core_pins[sig]
    x0, y0 = cx + dx_um, cy + dy_um
    hy = 4454.0 + idx * 12.0
    wps = [(x0, y0, "m2_core"), (x0, hy, "m1"), (px, hy, "m2"), (px, 4696.6, None)]
    PIN_ROUTES.append((sig, wps, (px, 4685.0), clyr))

pin_label_count = 0
for name, wps, pad_lbl_pt, clyr in PIN_ROUTES:
    xc, yc, first_lyr = wps[0]
    first_base = "m1" if first_lyr == "m1" else "m2"
    if clyr != first_base:
        add_via(xc, yc)
    route_segments(wps)
    for lx, ly in ((xc, yc), pad_lbl_pt):
        t = pya.Text(name, pya.Trans(_dbu(lx), _dbu(ly)))
        t.size = PIN_TEXT_SIZE_DBU
        top_cell.shapes(m2_lbl_lyr).insert(t)
        pin_label_count += 1


# ---------------------------------------------------------------------------
# 4 M2-safe Power Straps in verified followpin-free Y gaps (3840x3828 core @ 580,586):
#  - West PVDD01 (y=1786.0..1794.0) -> VDD West M2 ring
#  - West PVSS01 (y=3230.5..3239.0) -> GND West M2 ring (crosses VDD ring on M1 only!)
#  - East PVSS01 (y=1786.0..1794.0) -> GND East M2 ring (crosses VDD ring on M1 only!)
#  - East PVDD01 (y=3230.5..3239.0) -> VDD East M2 ring
# ---------------------------------------------------------------------------
def add_power_strap(y0, y1, ring_x0, ring_x1, pad_m1_end_x, pad_via_xs, pad_m2_x0, pad_m2_x1, net_name):
    ymid = (y0 + y1) / 2.0
    add_box(m1_layer, min(pad_m1_end_x, ring_x0), y0, max(pad_m1_end_x, ring_x1), y1)
    add_box(m2_layer, ring_x0, y0, ring_x1, y1)
    add_box(m2_layer, pad_m2_x0, y0, pad_m2_x1, y1)
    ring_xs = (ring_x0 + 3.0, ring_x1 - 3.0)
    via_ys = (ymid - 2.0, ymid + 2.0)
    for vx in ring_xs + tuple(pad_via_xs):
        for vy in via_ys:
            add_box(via_layer, vx - 0.75, vy - 0.75, vx + 0.75, vy + 0.75)
    t = pya.Text(net_name, pya.Trans(_dbu((pad_m2_x0 + pad_m2_x1) / 2.0), _dbu(ymid)))
    t.size = PIN_TEXT_SIZE_DBU
    top_cell.shapes(m2_lbl_lyr).insert(t)


vdd_rx_min = min(rings_um["VDD"]["x"]) + dx_um     # 1395.8..1405.8
vdd_rx_max = max(rings_um["VDD"]["x"]) + dx_um     # 3596.8..3606.8
gnd_rx_min = min(rings_um["GROUND"]["x"]) + dx_um  # 1408.8..1418.8
gnd_rx_max = max(rings_um["GROUND"]["x"]) + dx_um  # 3583.8..3593.8

add_power_strap(1786.0, 1794.0, vdd_rx_min,        vdd_rx_min + 10.0, 329.0,  (332.0,  336.0),  299.0,  339.0,  "VDD")
add_power_strap(3230.5, 3239.0, vdd_rx_max - 10.0, vdd_rx_max,        4671.0, (4664.0, 4668.0), 4661.0, 4701.0, "VDD")
add_power_strap(3230.5, 3239.0, gnd_rx_min,        gnd_rx_min + 10.0, 329.0,  (332.0,  336.0),  299.0,  339.0,  "GROUND")
add_power_strap(1786.0, 1794.0, gnd_rx_max - 10.0, gnd_rx_max,        4671.0, (4664.0, 4668.0), 4661.0, 4701.0, "GROUND")

# ---------------------------------------------------------------------------
# Silicon ID Block: OS0356 (drop official OS0356.gds into 9_gds_cdl/ once acquired)
# ---------------------------------------------------------------------------
if os.path.isfile(SILICON_ID_GDS):
    id_layout = pya.Layout()
    id_layout.dbu = DBU
    id_layout.read(SILICON_ID_GDS)
    id_top = id_layout.top_cell()
    id_cell = chip_layout.create_cell(id_top.name)
    id_cell.copy_tree(id_top)
    top_cell.insert(
        pya.CellInstArray(
            id_cell.cell_index(),
            pya.Trans(pya.Trans.R0, pya.Point(_dbu(SILICON_ID_X_UM), _dbu(SILICON_ID_Y_UM))),
        )
    )
    id_status = f"Official {SILICON_ID_GDS} inserted at ({SILICON_ID_X_UM}, {SILICON_ID_Y_UM})"
else:
    slot_cell = chip_layout.create_cell("OS0356_BLOCK_SLOT")
    bnd_lyr = chip_layout.layer(28, 0)
    slot_cell.shapes(bnd_lyr).insert(pya.Box(0, 0, _dbu(270.0), _dbu(60.0)))
    lbl = pya.Text("OS0356_SLOT_270x60", pya.Trans(_dbu(10.0), _dbu(25.0)))
    lbl.size = _dbu(8.0)
    slot_cell.shapes(bnd_lyr).insert(lbl)
    top_cell.insert(
        pya.CellInstArray(
            slot_cell.cell_index(),
            pya.Trans(pya.Trans.R0, pya.Point(_dbu(SILICON_ID_X_UM), _dbu(SILICON_ID_Y_UM))),
        )
    )
    id_status = (
        f"[WARNING] {SILICON_ID_GDS} not found; inserted 270x60 um OS0356_BLOCK_SLOT "
        f"at ({SILICON_ID_X_UM}, {SILICON_ID_Y_UM}) um — drop official OS0356.gds and re-run Stage 10!"
    )

chip_layout.write(OUTPUT_GDS)
print(f"[STAGE 10 DONE] Full-chip GDS -> {OUTPUT_GDS} (top={TOP_NAME}, {len(PIN_ROUTES)} pads, {pin_label_count} labels)")
print(id_status)
