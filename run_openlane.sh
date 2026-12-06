#!/usr/bin/env bash
# =============================================================================
#  run_openlane.sh — End-to-End Automation for PicoRISC-8 (pico_risc8 / OS0356)
#  Target  : clk = 30.00 ns (33.33 MHz), SCL 0.8um CP8D, frame5mmx5mm (5x5 mm)
#  Project : /labroot/OpenLane/Pico_RISC8
#
#  Usage   : ./run_openlane.sh              # Full automated flow (Stages 1-12)
#            ./run_openlane.sh --gui        # Run flow in terminal, then open KLayout GDS
#            ./run_openlane.sh --from N     # Resume from Stage N (1..12)
#            ./run_openlane.sh --only N     # Run only Stage N (1..12)
#            ./run_openlane.sh --netlist    # Open synthesized gate netlist (XDot)
#            ./run_openlane.sh --view-gds   # Open final OS0356 GDS in KLayout only
# =============================================================================

set -euo pipefail

export DESIGN_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
export DESIGN_NAME="pico_risc8"
export SILICON_ID="OS0356"

export HOME="${HOME:-/home/echiphub}"
export MY_DTECH_DIR_PATH="/home/echiphub/Desktop/PDKs/SCL_0.8_µm_PDK/SCL_CP8D_PDK_v1/digital_cp8d/my_dtech_cp8d"
export PDK_ROOT="$MY_DTECH_DIR_PATH/Open_Source_SCL_0.8micron_PDK_digital/open_source_scl_cp8d/open_pdks"
export PDK="scl_cp8d"
export KLAYOUT_PATH="$PDK_ROOT/$PDK/libs.tech/klayout"

PDK_DIR="$PDK_ROOT/$PDK"
TECH_LEF="$PDK_DIR/libs.tech/openlane/digital_cp8d/lef/tech_cp8d.lef"
CORE_LEF="$PDK_DIR/libs.ref/digital_cp8d/lef/core_cp8d.lef"
CORNER_LEF="$PDK_DIR/libs.ref/digital_cp8d/lef/corner_cp8d.lef"
PADS_LEF="$PDK_DIR/libs.ref/digital_cp8d/lef/pads_cp8d.lef"
STD_GDS="$PDK_DIR/libs.ref/digital_cp8d/gds/std_cells_cp8d.gds"
PADS_GDS="$PDK_DIR/libs.ref/digital_cp8d/gds/pads_cp8d.gds"
CORNER_GDS="$PDK_DIR/libs.ref/digital_cp8d/gds/CORNER.gds"
LAYER_MAP="$PDK_DIR/libs.tech/klayout/tech/scl_cp8d.map"
LYP_FILE="$PDK_DIR/libs.tech/klayout/tech/scl_cp8d.lyp"
PDK_VERILOG="$PDK_DIR/libs.ref/digital_cp8d/verilog/cp8d.v"
PDK_DRC_RULE="$PDK_DIR/libs.tech/klayout/tech/drc/cp8d_drc.drc"
PDK_LVS_RULE="$PDK_DIR/libs.tech/klayout/tech/lvs/lvs_os_scl_cp8d.lvs"
PADFRAME_GDS="/home/echiphub/Desktop/PDKs/SCL_0.8_µm_PDK/SCL_CP8D_PDK_v1/PadFrame_cp8d/Padframe_database/pad_frame_gds/frame5mmx5mm.gds"

DEF2GDS_PY="$DESIGN_DIR/9_gds_cdl/def2gds.py"
VERILOG2SPICE_PY="$DESIGN_DIR/9_gds_cdl/verilog2spice.py"
FILLER_STUBS_V="$DESIGN_DIR/2_tb/filler_stubs.v"

CFG="$DESIGN_DIR/config"
LOG_DIR="$DESIGN_DIR/logs"
LOG="$LOG_DIR/openlane_full_run.log"
mkdir -p "$DESIGN_DIR"/{1_rtl,2_tb,3_synthesis,4_floorplan,5_placement,6_cts,7_routing,8_signoff_timing_spef,9_gds_cdl,10_physical_verification,logs}

FROM_STAGE=1
ONLY_STAGE=0
HAS_FLOW_ARG=0
OPEN_GUI=0
OPEN_NETLIST=0

while [[ $# -gt 0 ]]; do
    case "$1" in
        --from)     FROM_STAGE="$2"; HAS_FLOW_ARG=1; shift 2 ;;
        --only)     ONLY_STAGE="$2"; HAS_FLOW_ARG=1; shift 2 ;;
        --gui)      OPEN_GUI=1; shift ;;
        --view-gds) OPEN_GUI=1; ONLY_STAGE=-1; shift ;;
        --netlist)  OPEN_NETLIST=1; shift ;;
        *) echo "[ERROR] Unknown argument: $1"; exit 1 ;;
    esac
done

# Viewer-only mode when --netlist is passed alone without --from/--only
if [[ $HAS_FLOW_ARG -eq 0 && $OPEN_NETLIST -eq 1 && $OPEN_GUI -eq 0 ]]; then
    ONLY_STAGE=-1
fi

[[ $FROM_STAGE -eq 1 && $ONLY_STAGE -eq 0 ]] && : > "$LOG"

should_run() {
    local n="$1"
    [[ $ONLY_STAGE -ne 0 && $n -ne $ONLY_STAGE ]] && return 1
    [[ $ONLY_STAGE -eq 0 && $n -lt $FROM_STAGE ]] && return 1
    return 0
}

run_cmd_logged() {
    local n="$1" name="$2"; shift 2
    echo "─── STAGE $n : $name ───" | tee -a "$LOG"
    set +e
    "$@" 2>&1 | tee -a "$LOG"
    local rc=${PIPESTATUS[0]}
    set -e
    [[ $rc -eq 0 ]] || { echo "[FAILED] Stage $n: $name ($rc)"; exit "$rc"; }
    echo "  ✔ Stage $n complete." | tee -a "$LOG"
}

should_run 1 && run_cmd_logged 1 "Synthesis (Yosys)" yosys -c "$CFG/yosys_script.tcl"
should_run 2 && run_cmd_logged 2 "Floorplan (OpenROAD)" openroad -exit "$CFG/floorplan_cp8d.tcl"
should_run 3 && run_cmd_logged 3 "PDN (OpenROAD)" openroad -exit "$CFG/pdn_cp8d.tcl"
should_run 4 && run_cmd_logged 4 "Placement (OpenROAD)" openroad -exit "$CFG/placement_cp8d.tcl"
should_run 5 && run_cmd_logged 5 "CTS & DRV/Timing Closure (OpenROAD)" openroad -exit "$CFG/cts_cp8d.tcl"

stage6_route_and_fix() {
    openroad -exit "$CFG/routing_cp8d.tcl"
    if [[ -f "$CFG/fix_via_poly_drc.py" ]]; then
        python3 "$CFG/fix_via_poly_drc.py" "$DESIGN_DIR/7_routing/${DESIGN_NAME}_rt.def"
    fi
}
should_run 6 && run_cmd_logged 6 "Routing (OpenROAD)" stage6_route_and_fix
should_run 7 && run_cmd_logged 7 "SPEF Extraction (OpenRCX)" openroad -exit "$CFG/rcx_cp8d.tcl"
should_run 8 && run_cmd_logged 8 "Signoff STA & SDF (OpenSTA)" openroad -exit "$CFG/run_sta.tcl"

stage9_core_gds_cdl() {
    klayout -b -zz \
        -rd in_def="$DESIGN_DIR/7_routing/${DESIGN_NAME}_rt.def" \
        -rd out_gds="$DESIGN_DIR/9_gds_cdl/${DESIGN_NAME}.gds" \
        -rd tech_lef="$TECH_LEF" \
        -rd cell_lefs="$CORE_LEF,$CORNER_LEF,$PADS_LEF" \
        -rd in_gds="$STD_GDS,$PADS_GDS,$CORNER_GDS" \
        -rd layer_map="$LAYER_MAP" \
        -r "$DEF2GDS_PY" | tee "$DESIGN_DIR/9_gds_cdl/core_gds.log"

    python3 "$VERILOG2SPICE_PY" \
        -spice "$DESIGN_DIR/9_gds_cdl/core_iolib_cp8d.cdl" \
        -verilog "$DESIGN_DIR/7_routing/${DESIGN_NAME}_rt_pwr.v" \
        -output "$DESIGN_DIR/9_gds_cdl/${DESIGN_NAME}.cdl" \
        -pos_pwr VDD \
        -neg_pwr GROUND \
        | tee "$DESIGN_DIR/9_gds_cdl/core_cdl.log"
}
should_run 9 && run_cmd_logged 9 "Core DEF -> GDS & CDL" stage9_core_gds_cdl

should_run 10 && run_cmd_logged 10 "Full-Chip GDS Assembly (5x5 mm, top=$SILICON_ID)" \
    klayout -b -zz -r "$DESIGN_DIR/9_gds_cdl/assemble_chip_gds.py"

stage11_phys_verif() {
    local pv="$DESIGN_DIR/10_physical_verification"
    local gds="$DESIGN_DIR/9_gds_cdl"

    klayout -b -zz \
        -rd input="$gds/${DESIGN_NAME}.gds" \
        -rd top_cell="$DESIGN_NAME" \
        -rd report1="$pv/scl_core_drc.txt" \
        -r "$PDK_DRC_RULE" | tee "$pv/core_drc.log"

    (
        cd "$pv"
        klayout -b -zz \
            -rd input="$gds/${DESIGN_NAME}.gds" \
            -rd schematic1="$gds/${DESIGN_NAME}.cdl" \
            -rd target_netlist1="$pv/${DESIGN_NAME}_extracted.cir" \
            -rd report="$pv/${DESIGN_NAME}.lvsdb" \
            -r "$PDK_LVS_RULE" | tee "$pv/scl_core_lvs.log"
    )
    grep -q "Congratulations! Netlists match." "$pv/scl_core_lvs.log" || return 1

    klayout -b -zz \
        -rd input="$gds/${SILICON_ID}_chip.gds" \
        -rd top_cell="$SILICON_ID" \
        -rd report1="$pv/scl_chip_drc.txt" \
        -r "$PDK_DRC_RULE" | tee "$pv/chip_drc.log"

    (
        cd "$pv"
        klayout -b -zz \
            -rd input="$gds/${SILICON_ID}_chip.gds" \
            -rd top_cell="$SILICON_ID" \
            -rd schematic1="$gds/${SILICON_ID}_chip.cdl" \
            -rd target_netlist1="$pv/${SILICON_ID}_chip_extracted.cir" \
            -rd report="$pv/${SILICON_ID}_chip.lvsdb" \
            -r "$PDK_LVS_RULE" | tee "$pv/scl_chip_lvs.log"
    )
    grep -q "Congratulations! Netlists match." "$pv/scl_chip_lvs.log" || return 1
    local core_drc chip_drc
    core_drc=$(grep -c '<item>' "$pv/scl_core_drc.txt" || true)
    chip_drc=$(grep -c '<item>' "$pv/scl_chip_drc.txt" || true)
    echo "DRC Summary: Core=$core_drc, Chip=$chip_drc"
    [[ "$core_drc" -eq 0 && "$chip_drc" -eq 0 ]] || return 1
}
should_run 11 && run_cmd_logged 11 "Physical Verification (Core & Chip DRC + LVS)" stage11_phys_verif

stage12_sdf_sims() {
    local tb="$DESIGN_DIR/2_tb"
    iverilog -g2005 -gspecify -Ttyp -o "$tb/sim_sdf.vvp" \
        "$PDK_VERILOG" \
        "$FILLER_STUBS_V" \
        "$DESIGN_DIR/7_routing/${DESIGN_NAME}_rt_sim.v" \
        "$tb/tb_${DESIGN_NAME}_postlay.v"
    vvp "$tb/sim_sdf.vvp" | tee "$tb/sdf_postlay.log"
    grep -q "PICO_RISC8_SDF_PASS" "$tb/sdf_postlay.log"
}
should_run 12 && run_cmd_logged 12 "SDF Post-Layout Simulation" stage12_sdf_sims

if [[ $OPEN_NETLIST -eq 1 && -f "$DESIGN_DIR/3_synthesis/${DESIGN_NAME}_sys.v" ]]; then
    local_dot="$DESIGN_DIR/3_synthesis/${DESIGN_NAME}_gates.dot"
    local_xdot="$DESIGN_DIR/3_synthesis/${DESIGN_NAME}_gates.xdot"
    if [[ ! -f "$local_xdot" || "$DESIGN_DIR/3_synthesis/${DESIGN_NAME}_sys.v" -nt "$local_xdot" ]]; then
        yosys -q -p "read_liberty -lib $CFG/cp8d_core_typ.lib; read_verilog $DESIGN_DIR/3_synthesis/${DESIGN_NAME}_sys.v; hierarchy -top $DESIGN_NAME; show -colors 1 -stretch -format dot -prefix $DESIGN_DIR/3_synthesis/${DESIGN_NAME}_gates $DESIGN_NAME"
        dot -Gnslimit=2 -Gnslimit1=2 -Gmclimit=0.5 -Txdot "$local_dot" -o "$local_xdot"
    fi
    GDK_BACKEND=x11 python3 -c '
import re, subprocess, sys
from xdot.ui.window import DotWindow, Gtk
ver = re.search(rb"version (\S+)", subprocess.check_output(["dot", "-V"], stderr=subprocess.STDOUT)).group(1).decode("ascii")
win = DotWindow()
win.dotwidget.filter = None
win.dotwidget.graphviz_version = ver
win.open_file(sys.argv[1])
win.connect("delete-event", Gtk.main_quit)
Gtk.main()
' "$local_xdot" >/dev/null 2>&1 &
fi

if [[ $OPEN_GUI -eq 1 && -f "$DESIGN_DIR/9_gds_cdl/${SILICON_ID}_chip.gds" ]]; then
    echo "Opening final chip GDS in KLayout GUI: $DESIGN_DIR/9_gds_cdl/${SILICON_ID}_chip.gds"
    GDK_BACKEND=x11 klayout -e -l "$LYP_FILE" "$DESIGN_DIR/9_gds_cdl/${SILICON_ID}_chip.gds" >/dev/null 2>&1 &
fi
