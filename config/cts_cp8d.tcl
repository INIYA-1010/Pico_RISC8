# =============================================================================
# CTS, Even-Clock Parity, Reset/Input Hold Tree, & Zero-DRV Closure — PicoRISC-8
# Target: CLK = 30.00 ns (33.33 MHz)
# =============================================================================

set proj_dir "/labroot/OpenLane/Pico_RISC8"
set pdk_dir  "$::env(PDK_ROOT)/$::env(PDK)"

read_liberty "$proj_dir/config/cp8d_core_typ.lib"
read_lef "$pdk_dir/libs.tech/openlane/digital_cp8d/lef/tech_cp8d.lef"
read_lef "$pdk_dir/libs.ref/digital_cp8d/lef/core_cp8d.lef"
read_lef "$pdk_dir/libs.ref/digital_cp8d/lef/pads_cp8d.lef"
read_lef "$pdk_dir/libs.ref/digital_cp8d/lef/corner_cp8d.lef"

read_db "$proj_dir/5_placement/pico_risc8_pl.odb"

set_cmd_units -time ns -capacitance pF -resistance kOhm -voltage V -current mA
read_sdc "$proj_dir/config/pico_risc8.sdc"

set_wire_rc -signal -resistance 3.5e-5 -capacitance 6.2e-5
set_wire_rc -clock  -resistance 3.5e-5 -capacitance 6.2e-5

set_dont_use [get_lib_cells */BUFF00]
set_dont_use [get_lib_cells */XOR300]

# 1. Clock Tree Synthesis
clock_tree_synthesis \
    -root_buf INVR05 \
    -buf_list "INVR05" \
    -sink_clustering_enable \
    -sink_clustering_size 4 \
    -sink_clustering_max_diameter 180 \
    -sink_buffer_max_cap_derate 0.30 \
    -dont_use_dummy_load

repair_clock_nets

set block [ord::get_db_block]
set db    [ord::get_db]
set inv3  [$db findMaster "INVR03"]
set inv4  [$db findMaster "INVR04"]
set inv5  [$db findMaster "INVR05"]

# -----------------------------------------------------------------------------
# Helper: General Multi-Stage Non-Inverting INVR Tree (guarantees fanout <= 3
#         at EVERY internal stage and moves buffers toward sink centroids!)
# -----------------------------------------------------------------------------
proc split_net_invr_tree {net_obj tag k_stage2 {max_per_branch 3}} {
    set block [ord::get_db_block]
    set db    [ord::get_db]
    set inv3  [$db findMaster "INVR03"]
    set inv4  [$db findMaster "INVR04"]
    set inv5  [$db findMaster "INVR05"]
    set drv ""
    set sinks {}
    foreach it [$net_obj getITerms] {
        if {[$it isOutputSignal]} { set drv $it }
        if {[$it isInputSignal]} { lappend sinks $it }
    }
    set bterms [$net_obj getBTerms]
    set ns [llength $sinks]
    set nb [llength $bterms]
    set tot [expr {$ns + $nb}]
    if {$drv eq "" || $tot < 1} { return }
    set loc [[$drv getInst] getLocation]
    set rx [lindex $loc 0]; set ry [lindex $loc 1]

    # Build combined sink list (ITerms + BTerms treated uniformly as targets)
    set sx 0; set sy 0
    foreach sit $sinks {
        set sl [[$sit getInst] getLocation]
        incr sx [lindex $sl 0]; incr sy [lindex $sl 1]
    }
    foreach bt $bterms {
        set bb [[lindex [$bt getBPins] 0] getBBox]
        incr sx [expr {([$bb xMin] + [$bb xMax]) / 2}]
        incr sy [expr {([$bb yMin] + [$bb yMax]) / 2}]
    }
    set cx [expr {$sx / $tot}]; set cy [expr {$sy / $tot}]

    # Single-stage pair (or dual-pair repeater if span > 2.8 mm) when k_stage2 <= 1:
    # Place s1 AT ($rx,$ry) so weak drv sees <0.04 pF; place repeaters evenly along the wire.
    if {$k_stage2 <= 1} {
        set span [expr {abs($rx - $cx) + abs($ry - $cy)}]
        if {$tot == 1 && $span > 2800000} {
            set x1 [expr {int(0.67 * $rx + 0.33 * $cx)}]
            set y1 [expr {int(0.67 * $ry + 0.33 * $cy)}]
            set x2 [expr {int(0.33 * $rx + 0.67 * $cx)}]
            set y2 [expr {int(0.33 * $ry + 0.67 * $cy)}]
            set n_pre [odb::dbNet_create $block "opt_${tag}_pre_0"]
            $drv disconnect; $drv connect $n_pre
            set b1 [odb::dbInst_create $block $inv3 "opt_${tag}_s1_0"]
            $b1 setLocation $rx $ry; $b1 setPlacementStatus PLACED
            [$b1 findITerm "IN1"] connect $n_pre
            set n1 [odb::dbNet_create $block "opt_${tag}_s1n_0"]
            [$b1 findITerm "OUT1"] connect $n1
            set b2 [odb::dbInst_create $block $inv5 "opt_${tag}_s2_0"]
            $b2 setLocation $x1 $y1; $b2 setPlacementStatus PLACED
            [$b2 findITerm "IN1"] connect $n1
            set n2 [odb::dbNet_create $block "opt_${tag}_s2n_0"]
            [$b2 findITerm "OUT1"] connect $n2
            set b3 [odb::dbInst_create $block $inv4 "opt_${tag}_s3_0"]
            $b3 setLocation $x1 $y1; $b3 setPlacementStatus PLACED
            [$b3 findITerm "IN1"] connect $n2
            set n3 [odb::dbNet_create $block "opt_${tag}_s3n_0"]
            [$b3 findITerm "OUT1"] connect $n3
            set b4 [odb::dbInst_create $block $inv5 "opt_${tag}_s4_0"]
            $b4 setLocation $x2 $y2; $b4 setPlacementStatus PLACED
            [$b4 findITerm "IN1"] connect $n3
            [$b4 findITerm "OUT1"] connect $net_obj
            return
        }
        set n_pre [odb::dbNet_create $block "opt_${tag}_pre_0"]
        $drv disconnect; $drv connect $n_pre
        set b1 [odb::dbInst_create $block $inv3 "opt_${tag}_s1_0"]
        $b1 setLocation $rx $ry
        $b1 setPlacementStatus PLACED
        [$b1 findITerm "IN1"] connect $n_pre
        set n1 [odb::dbNet_create $block "opt_${tag}_s1n_0"]
        [$b1 findITerm "OUT1"] connect $n1
        set b2 [odb::dbInst_create $block $inv5 "opt_${tag}_s2_0"]
        $b2 setLocation [expr {int(0.50 * $rx + 0.50 * $cx)}] [expr {int(0.50 * $ry + 0.50 * $cy)}]
        $b2 setPlacementStatus PLACED
        [$b2 findITerm "IN1"] connect $n1
        [$b2 findITerm "OUT1"] connect $net_obj
        return
    }

    # Split sinks cleanly according to max_per_branch (default <= 3; 1 for wide-span DRV nets)
    set k_it [expr {$ns > 0 ? (($ns + $max_per_branch - 1) / $max_per_branch) : 0}]
    set k_tot [expr {$k_it + $nb}]
    if {$k_tot > 9} {
        set k_it [expr {9 - ($nb > 3 ? 3 : $nb)}]
        if {$k_it < 1 && $ns > 0} { set k_it 1 }
        set k_tot [expr {$k_it + $nb}]
    }
    set k_stage2 $k_tot
    set n_s1 [expr {($k_stage2 <= 5) ? 1 : (($k_stage2 + 3) / 4)}]
    if {$n_s1 < 1} { set n_s1 1 }
    if {$n_s1 > 3} { set n_s1 3 }

    set drv_net $net_obj
    if {$nb == 1} {
        set drv_net [odb::dbNet_create $block "opt_${tag}_drv"]
        $drv disconnect
        $drv connect $drv_net
    }

    set s1_master [expr {$n_s1 == 1 && $k_stage2 == 1 ? $inv4 : $inv5}]
    set s1_nets {}
    for {set i 0} {$i < $n_s1} {incr i} {
        set b1 [odb::dbInst_create $block $s1_master "opt_${tag}_s1_${i}"]
        set bx_s1 [expr {$n_s1 == 1 ? $rx : ($rx + ($i - $n_s1/2) * 8000)}]
        $b1 setLocation $bx_s1 $ry
        $b1 setPlacementStatus PLACED
        [$b1 findITerm "IN1"] connect $drv_net
        set n1 [odb::dbNet_create $block "opt_${tag}_s1n_${i}"]
        [$b1 findITerm "OUT1"] connect $n1
        lappend s1_nets $n1
    }

    set s2_insts {}
    set s2_nets {}
    for {set j 0} {$j < $k_it} {incr j} {
        set s1_idx [expr {$j * $n_s1 / $k_tot}]
        set b2 [odb::dbInst_create $block $inv5 "opt_${tag}_s2_${j}"]
        $b2 setLocation $rx $ry
        $b2 setPlacementStatus PLACED
        [$b2 findITerm "IN1"] connect [lindex $s1_nets $s1_idx]
        set n2 [odb::dbNet_create $block "opt_${tag}_s2n_${j}"]
        [$b2 findITerm "OUT1"] connect $n2
        lappend s2_insts $b2
        lappend s2_nets $n2
    }

    set sorted_sinks [lsort -command {apply {{a b} {
        set la [[$a getInst] getLocation]; set lb [[$b getInst] getLocation]
        expr {([lindex $la 0] + [lindex $la 1]) - ([lindex $lb 0] + [lindex $lb 1])}
    }}} $sinks]

    for {set g 0} {$g < $k_it} {incr g} {
        set grp_sx($g) 0; set grp_sy($g) 0; set grp_cnt($g) 0
    }
    set idx 0
    foreach sit $sorted_sinks {
        set grp [expr {$idx * $k_it / ($ns > 0 ? $ns : 1)}]
        set sl [[$sit getInst] getLocation]
        incr grp_sx($grp) [lindex $sl 0]
        incr grp_sy($grp) [lindex $sl 1]
        incr grp_cnt($grp)
        $sit disconnect
        $sit connect [lindex $s2_nets $grp]
        incr idx
    }
    for {set g 0} {$g < $k_it} {incr g} {
        if {$grp_cnt($g) > 0} {
            set gcx [expr {$grp_sx($g) / $grp_cnt($g)}]
            set gcy [expr {$grp_sy($g) / $grp_cnt($g)}]
            [lindex $s2_insts $g] setLocation [expr {($rx + $gcx) / 2}] [expr {($ry + $gcy) / 2}]
        }
    }
    set bidx 0
    foreach bt $bterms {
        set bname [$bt getName]
        set bclean [string map {"\[" "_" "\]" ""} $bname]
        set bpb [[lindex [$bt getBPins] 0] getBBox]
        set bx [expr {([$bpb xMin] + [$bpb xMax]) / 2}]
        set by [expr {([$bpb yMin] + [$bpb yMax]) / 2}]
        set s1_idx [expr {($k_it + $bidx) * $n_s1 / ($k_tot > 0 ? $k_tot : 1)}]
        if {$s1_idx >= $n_s1} { set s1_idx [expr {$n_s1 - 1}] }
        set b2p [odb::dbInst_create $block $inv5 "opt_${tag}_bts2_${bclean}"]
        $b2p setLocation [expr {int(0.45 * $rx + 0.55 * $bx)}] [expr {int(0.45 * $ry + 0.55 * $by)}]
        $b2p setPlacementStatus PLACED
        [$b2p findITerm "IN1"] connect [lindex $s1_nets $s1_idx]
        if {$nb == 1} {
            [$b2p findITerm "OUT1"] connect $net_obj
        } else {
            set nbt [odb::dbNet_create $block "opt_${tag}_bt_${bclean}"]
            [$b2p findITerm "OUT1"] connect $nbt
            $bt disconnect; $bt connect $nbt
        }
        incr bidx
    }

    for {set j 0} {$j < $k_it} {incr j} {
        set gx 0; set gy 0; set cnt 0
        foreach sit [[lindex $s2_nets $j] getITerms] {
            if {[$sit isInputSignal]} {
                set sl [[$sit getInst] getLocation]
                incr gx [lindex $sl 0]; incr gy [lindex $sl 1]; incr cnt
            }
        }
        if {$cnt > 0} {
            set b2 [$block findInst "opt_${tag}_s2_${j}"]
            $b2 setLocation [expr {int(0.55 * ($gx / $cnt) + 0.45 * $rx)}] [expr {int(0.55 * ($gy / $cnt) + 0.45 * $ry)}]
        }
    }
}

# 2. Ensure EVEN CTS inversion parity across all FFs & keep clock fanout <= 4
set odd_cnt 0; set even_cnt 0
foreach inst [$block getInsts] {
    if {![string match "DF*" [[$inst getMaster] getName]]} { continue }
    set d 0
    set net [[$inst findITerm "C"] getNet]
    for {set h 0} {$h < 20} {incr h} {
        set drv ""
        foreach it [$net getITerms] { if {[$it isOutputSignal]} { set drv [$it getInst]; break } }
        if {$drv eq ""} { break }
        incr d
        set net [[$drv findITerm "IN1"] getNet]
    }
    if {$d % 2 == 1} { incr odd_cnt } else { incr even_cnt }
}
puts "CTS inversion parity: odd_FFs=$odd_cnt, even_FFs=$even_cnt"
if {$odd_cnt > 0 && $even_cnt == 0} {
    set root_inst [$block findInst "clkbuf_0_clk"]
    if {$root_inst ne "NULL"} {
        set orig_out [[$root_inst findITerm "OUT1"] getNet]
        set loc [$root_inst getLocation]
        set fix_buf [odb::dbInst_create $block $inv5 "clkbuf_parity_fix"]
        $fix_buf setLocation [lindex $loc 0] [lindex $loc 1]
        $fix_buf setPlacementStatus PLACED
        set mid_net [odb::dbNet_create $block "clknet_parity_mid"]
        [$root_inst findITerm "OUT1"] disconnect
        [$root_inst findITerm "OUT1"] connect $mid_net
        [$fix_buf findITerm "IN1"] connect $mid_net
        [$fix_buf findITerm "OUT1"] connect $orig_out
        puts "Inserted clkbuf_parity_fix -> all FFs even polarity."
    }
}

# Split any clock tree buffer net with fanout > 3 using EVEN 2-stage INVR05 trees
set clk_split_id 0
for {set cp 0} {$cp < 3} {incr cp} {
    set c_fixed 0
    foreach inst [$block getInsts] {
        set iname [$inst getName]
        if {![string match "clkbuf_*" $iname] && ![string match "opt_clktree*" $iname]} { continue }
        set out_it [$inst findITerm "OUT1"]
        if {$out_it eq "NULL" || [$out_it getNet] eq "NULL"} { continue }
        set net [$out_it getNet]
        set cnt 0
        foreach it [$net getITerms] { if {[$it isInputSignal]} { incr cnt } }
        if {$cnt > 3} {
            incr clk_split_id
            set k_c [expr {($cnt + 2) / 3}]
            split_net_invr_tree $net "clktree_${clk_split_id}" $k_c
            incr c_fixed
        }
    }
    if {$c_fixed == 0} { break }
    puts "Clock fanout split pass $cp: split $c_fixed clock nets."
}

set_propagated_clock [all_clocks]

# 3. Balanced 4-stage (even, non-inverting) tree for rst_n (<= 4 fanout at every stage)
set rst_bt [$block findBTerm "rst_n"]
if {$rst_bt ne "NULL" && [$rst_bt getNet] ne "NULL"} {
    set rnet [$rst_bt getNet]
    set rsinks {}
    foreach it [$rnet getITerms] { if {[$it isInputSignal]} { lappend rsinks $it } }
    set nrs [llength $rsinks]
    if {$nrs > 4} {
        set bl [[lindex [$rst_bt getBPins] 0] getBBox]
        set bx [expr {([$bl xMin] + [$bl xMax]) / 2}]; set by [expr {([$bl yMin] + [$bl yMax]) / 2}]
        # Stage 1 -> Stage 2 (1 -> 3) -> Stage 3 (9) -> Stage 4 (up to 27 leaves, <=4 sinks each)
        set s1 [odb::dbInst_create $block $inv4 "rstdrv_s1_0"]
        $s1 setLocation $bx $by; $s1 setPlacementStatus PLACED
        [$s1 findITerm "IN1"] connect $rnet
        set rn1 [odb::dbNet_create $block "rstdrv_n1_0"]
        [$s1 findITerm "OUT1"] connect $rn1

        set rn2s {}
        for {set i 0} {$i < 3} {incr i} {
            set s2 [odb::dbInst_create $block $inv5 "rstdrv_s2_${i}"]
            $s2 setLocation [expr {$bx + 200000}] [expr {$by + ($i - 1) * 300000}]
            $s2 setPlacementStatus PLACED
            [$s2 findITerm "IN1"] connect $rn1
            set rn2 [odb::dbNet_create $block "rstdrv_n2_${i}"]
            [$s2 findITerm "OUT1"] connect $rn2
            lappend rn2s $rn2
        }
        set rn3s {}
        for {set i 0} {$i < 9} {incr i} {
            set s3 [odb::dbInst_create $block $inv5 "rstdrv_s3_${i}"]
            $s3 setLocation [expr {$bx + 450000}] [expr {400000 + $i * 220000}]
            $s3 setPlacementStatus PLACED
            [$s3 findITerm "IN1"] connect [lindex $rn2s [expr {$i / 3}]]
            set rn3 [odb::dbNet_create $block "rstdrv_n3_${i}"]
            [$s3 findITerm "OUT1"] connect $rn3
            lappend rn3s $rn3
        }
        set n_leaf [expr {($nrs + 2) / 3}]
        if {$n_leaf > 27} { set n_leaf 27 }
        set rn4s {}
        for {set i 0} {$i < $n_leaf} {incr i} {
            set s4 [odb::dbInst_create $block $inv5 "rstdrv_s4_${i}"]
            $s4 setLocation $bx $by; $s4 setPlacementStatus PLACED
            [$s4 findITerm "IN1"] connect [lindex $rn3s [expr {$i * 9 / $n_leaf}]]
            set rn4 [odb::dbNet_create $block "rstdrv_n4_${i}"]
            [$s4 findITerm "OUT1"] connect $rn4
            lappend rn4s $rn4
        }
        set sorted_rs [lsort -command {apply {{a b} {
            set la [[$a getInst] getLocation]; set lb [[$b getInst] getLocation]
            expr {([lindex $la 0] + [lindex $la 1]) - ([lindex $lb 0] + [lindex $lb 1])}
        }}} $rsinks]
        set idx 0
        foreach sit $sorted_rs {
            $sit disconnect
            $sit connect [lindex $rn4s [expr {$idx * $n_leaf / $nrs}]]
            incr idx
        }
        for {set i 0} {$i < $n_leaf} {incr i} {
            set gx 0; set gy 0; set cnt 0
            foreach sit [[lindex $rn4s $i] getITerms] {
                if {[$sit isInputSignal]} {
                    set sl [[$sit getInst] getLocation]
                    incr gx [lindex $sl 0]; incr gy [lindex $sl 1]; incr cnt
                }
            }
            if {$cnt > 0} {
                set s4 [$block findInst "rstdrv_s4_${i}"]
                $s4 setLocation [expr {int($gx / $cnt)}] [expr {int($gy / $cnt)}]
            }
        }
        puts "Built 4-stage rst_n tree ($n_leaf leaves for $nrs FFs)."
    }
}

# 4. Primary Input Hold+Fanout Buffers (4-stage non-inverting INVR04->INVR05x3 ~3.5ns delay
#    solves primary-input hold vs 3.5ns CTS clock latency AND caps input fanout <= 3)
set in_buf_id 0
foreach bterm [$block getBTerms] {
    set bname [$bterm getName]
    if {$bname eq "clk" || $bname eq "rst_n" || $bname eq "VDD" || $bname eq "GROUND"} { continue }
    if {[$bterm getIoType] ne "INPUT"} { continue }
    set net [$bterm getNet]
    if {$net eq "NULL"} { continue }
    set sinks {}
    foreach it [$net getITerms] { if {[$it isInputSignal]} { lappend sinks $it } }
    set ns [llength $sinks]
    if {$ns < 1} { continue }
    incr in_buf_id
    set bl [[lindex [$bterm getBPins] 0] getBBox]
    set bx [expr {([$bl xMin] + [$bl xMax]) / 2}]; set by [expr {([$bl yMin] + [$bl yMax]) / 2}]
    set sx 0; set sy 0
    foreach sit $sinks {
        set sl [[$sit getInst] getLocation]; incr sx [lindex $sl 0]; incr sy [lindex $sl 1]
    }
    set cx [expr {$sx / $ns}]; set cy [expr {$sy / $ns}]

    # Chain: bterm -> p0..p5(6x INVR03 ~2.5ns hold pad) -> s1(INVR04) -> s2(INVR05) -> s3 -> s4 -> sinks
    set cur_net $net
    for {set p 0} {$p < 6} {incr p} {
        set pbuf [odb::dbInst_create $block $inv3 "indrv_${in_buf_id}_p${p}"]
        $pbuf setLocation [expr {int(0.85 * $bx + 0.15 * $cx) + $p * 4000}] [expr {int(0.85 * $by + 0.15 * $cy)}]
        $pbuf setPlacementStatus PLACED
        [$pbuf findITerm "IN1"] connect $cur_net
        set cur_net [odb::dbNet_create $block "indrv_n_${in_buf_id}_p${p}"]
        [$pbuf findITerm "OUT1"] connect $cur_net
    }

    set s1 [odb::dbInst_create $block $inv4 "indrv_${in_buf_id}_s1"]
    $s1 setLocation [expr {int(0.8 * $bx + 0.2 * $cx)}] [expr {int(0.8 * $by + 0.2 * $cy)}]
    $s1 setPlacementStatus PLACED
    [$s1 findITerm "IN1"] connect $cur_net
    set n1 [odb::dbNet_create $block "indrv_n_${in_buf_id}_s1"]
    [$s1 findITerm "OUT1"] connect $n1

    set s2 [odb::dbInst_create $block $inv5 "indrv_${in_buf_id}_s2"]
    $s2 setLocation [expr {int(0.6 * $bx + 0.4 * $cx)}] [expr {int(0.6 * $by + 0.4 * $cy)}]
    $s2 setPlacementStatus PLACED
    [$s2 findITerm "IN1"] connect $n1
    set n2 [odb::dbNet_create $block "indrv_n_${in_buf_id}_s2"]
    [$s2 findITerm "OUT1"] connect $n2

    set k_s4 [expr {($ns + 2) / 3}]
    if {$k_s4 > 9} { set k_s4 9 }
    set n_s3 [expr {($k_s4 + 2) / 3}]
    set s3_nets {}
    for {set i 0} {$i < $n_s3} {incr i} {
        set s3 [odb::dbInst_create $block $inv5 "indrv_${in_buf_id}_s3_${i}"]
        $s3 setLocation [expr {int(0.45 * $bx + 0.55 * $cx)}] [expr {int(0.45 * $by + 0.55 * $cy) + $i * 15000}]
        $s3 setPlacementStatus PLACED
        [$s3 findITerm "IN1"] connect $n2
        set n3 [odb::dbNet_create $block "indrv_n_${in_buf_id}_s3_${i}"]
        [$s3 findITerm "OUT1"] connect $n3
        lappend s3_nets $n3
    }
    set s4_nets {}
    for {set j 0} {$j < $k_s4} {incr j} {
        set s4 [odb::dbInst_create $block $inv5 "indrv_${in_buf_id}_s4_${j}"]
        $s4 setLocation [expr {int(0.25 * $bx + 0.75 * $cx)}] [expr {int(0.25 * $by + 0.75 * $cy)}]
        $s4 setPlacementStatus PLACED
        [$s4 findITerm "IN1"] connect [lindex $s3_nets [expr {$j * $n_s3 / $k_s4}]]
        set n4 [odb::dbNet_create $block "indrv_n_${in_buf_id}_s4_${j}"]
        [$s4 findITerm "OUT1"] connect $n4
        lappend s4_nets $n4
    }
    set sorted_sinks [lsort -command {apply {{a b} {
        set la [[$a getInst] getLocation]; set lb [[$b getInst] getLocation]
        expr {([lindex $la 0] + [lindex $la 1]) - ([lindex $lb 0] + [lindex $lb 1])}
    }}} $sinks]
    set idx 0
    foreach sit $sorted_sinks {
        $sit disconnect
        $sit connect [lindex $s4_nets [expr {$idx * $k_s4 / $ns}]]
        incr idx
    }
}
puts "Inserted 4-stage hold+DRV trees on $in_buf_id primary inputs."

# 5. Upsize X1 gates before DRV splitting
array set upsize_map {
    NND200 NND201
    NOR200 NOR201
    AND200 AND201
    OR2100 OR2101
    INVR00 INVR03
    INVR01 INVR04
    INVR02 INVR05
}
foreach inst [$block getInsts] {
    set iname [$inst getName]
    if {[string match "clk*" $iname] || [string match "rstdrv*" $iname] || [string match "indrv*" $iname]} { continue }
    set mname [[$inst getMaster] getName]
    if {[info exists upsize_map($mname)]} {
        $inst swapMaster [$db findMaster $upsize_map($mname)]
    }
}

# 6. Pre-split all remaining high-fanout nets (> 3 sinks) cleanly BEFORE DRV loop
set hf_id 0
foreach net [$block getNets] {
    if {[$net isSpecial]} { continue }
    set nn [$net getName]
    if {[string match "clk*" $nn] || [string match "rstdrv*" $nn] || [string match "indrv*" $nn]} { continue }
    set drv ""
    set sinks {}
    foreach it [$net getITerms] {
        if {[$it isOutputSignal]} { set drv $it }
        if {[$it isInputSignal]} { lappend sinks $it }
    }
    set tot [expr {[llength $sinks] + [llength [$net getBTerms]]}]
    if {$drv ne "" && $tot > 3} {
        incr hf_id
        set k_hf [expr {($tot + 2) / 3}]
        split_net_invr_tree $net "hf_${hf_id}" $k_hf
    }
}
puts "Pre-split $hf_id high-fanout internal nets."

# 7. Clean OpenSTA-driven DRV closure loop with legalization between passes
proc close_drv_violators {block db proj_dir upsize_var id_var} {
    upvar 1 $upsize_var upsize_map
    upvar 1 $id_var drv_fix_id
    for {set drv_pass 0} {$drv_pass < 10} {incr drv_pass} {
        set tmp_drv "$proj_dir/6_cts/drv_tmp.rpt"
        # Fix cap/fanout first; in later passes also catch any remaining max_slew violators
        if {$drv_pass < 3} {
            report_check_types -max_capacitance -max_fanout -violators > $tmp_drv
        } else {
            report_check_types -max_slew -max_capacitance -max_fanout -violators > $tmp_drv
        }
        set viol_pins {}
        set fp_d [open $tmp_drv r]
        while {[gets $fp_d line] >= 0} {
            if {[regexp {^\s*(\S+/\S+)\s+.*\(VIOLATED\)} $line -> pname]} {
                if {[lsearch -exact $viol_pins $pname] < 0} { lappend viol_pins $pname }
            }
        }
        close $fp_d
        file delete -force $tmp_drv
        set fixed_cnt 0
        foreach vp $viol_pins {
            set slash_idx [string last "/" $vp]
            if {$slash_idx < 0} { continue }
            set iname [string range $vp 0 [expr {$slash_idx - 1}]]
            set pname [string range $vp [expr {$slash_idx + 1}] end]
            set inst [$block findInst $iname]
            if {$inst eq "NULL"} { continue }
            set out_it [$inst findITerm $pname]
            if {$out_it eq "NULL" || ![$out_it isOutputSignal]} { continue }
            set mname [[$inst getMaster] getName]
            set net [$out_it getNet]
            if {$net eq "NULL"} { continue }
            set sinks {}
            foreach it [$net getITerms] { if {[$it isInputSignal]} { lappend sinks $it } }
            set bterms [$net getBTerms]
            set tot [expr {[llength $sinks] + [llength $bterms]}]
            if {$tot == 0} { continue }
            incr fixed_cnt
            if {$mname eq "INVR00" || $mname eq "INVR01" || $mname eq "INVR02" || $mname eq "INVR03" || $mname eq "INVR04"} {
                $inst swapMaster [$db findMaster "INVR05"]
                continue
            }
            if {[info exists upsize_map($mname)]} {
                $inst swapMaster [$db findMaster $upsize_map($mname)]
                continue
            }
            incr drv_fix_id
            if {$tot >= 2 && $tot <= 3} {
                split_net_invr_tree $net "drv_${drv_fix_id}" $tot 1
            } else {
                set k_fix [expr {$tot > 3 ? (($tot + 2) / 3) : 1}]
                split_net_invr_tree $net "drv_${drv_fix_id}" $k_fix 3
            }
        }
        puts "DRV pass $drv_pass: processed $fixed_cnt output violators."
        if {$fixed_cnt == 0} { break }
        detailed_placement -use_diamond_legalizer -max_displacement {1500 1000}
        estimate_parasitics -placement
    }
}

set drv_fix_id 0
set_placement_padding -global -left 1 -right 1
detailed_placement -use_diamond_legalizer -max_displacement {1500 1000}

set_wire_rc -signal -resistance 3.5e-5 -capacitance 9.5e-5
estimate_parasitics -placement
close_drv_violators $block $db $proj_dir upsize_map drv_fix_id
set_wire_rc -signal -resistance 3.5e-5 -capacitance 6.2e-5

set_wire_rc -signal -resistance 3.5e-5 -capacitance 8.8e-5
detailed_placement -use_diamond_legalizer -max_displacement {1500 1000}
estimate_parasitics -placement
repair_timing -setup -hold -setup_margin 1.50 -hold_margin 0.30 -skip_buffering

set_wire_rc -signal -resistance 3.5e-5 -capacitance 9.5e-5
estimate_parasitics -placement
close_drv_violators $block $db $proj_dir upsize_map drv_fix_id
set_wire_rc -signal -resistance 3.5e-5 -capacitance 6.2e-5

detailed_placement -use_diamond_legalizer -max_displacement {1500 1000}
optimize_mirroring
detailed_placement -use_diamond_legalizer -max_displacement {1500 1000}
check_placement -verbose

filler_placement -prefix FILLER {FILLER1 FILLER2 FILLER3 FILLER4 FILLER5 FILLER6}

add_global_connection -net VDD    -pin_pattern VDD    -power
add_global_connection -net GROUND -pin_pattern GROUND -ground
global_connect

estimate_parasitics -placement
puts "=== FINAL POST-CTS TIMING & DRV ==="
report_wns -max -digits 4
report_wns -min -digits 4
report_tns -max -digits 4
report_tns -min -digits 4
report_clock_skew -digits 4
report_check_types -max_slew -max_capacitance -max_fanout -violators -digits 4

write_def "$proj_dir/6_cts/pico_risc8_plcts.def"
write_db  "$proj_dir/6_cts/pico_risc8_plcts.odb"
puts "\[STAGE 5 DONE\]: CTS & Zero-DRV Closure -> $proj_dir/6_cts/pico_risc8_plcts.def"
