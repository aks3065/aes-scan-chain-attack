#======================================================================
# dc_nangate.tcl - synthesize the AES-128 core in Nangate 45nm so the
# netlist matches the Nangate ATPG library used in the s27 Tessent flow.
# Run:  dc_shell -f dc_nangate.tcl | tee synth_nangate.log
#======================================================================

# ---- Library (Nangate 45nm) ----------------------------------------
# If the .db is NOT in the current folder, uncomment and set the path:
# set search_path [concat $search_path /path/to/nangate/db]   ;# <-- EDIT if needed
set target_library {NangateOpenCellLibrary_typical.db}
set link_library   {* NangateOpenCellLibrary_typical.db}

# ---- Read the RTL --------------------------------------------------
read_verilog aes128.v
current_design aes128
link

# ---- Constraints (Nangate-compatible) ------------------------------
source constraints_nangate.sdc

check_design
check_timing

# ---- Synthesize ----------------------------------------------------
# Use compile if you do not have a DC-Ultra license.
compile_ultra -no_autoungroup
# compile -map_effort high

# ---- Reports -------------------------------------------------------
report_area   > area_report.rpt
report_timing > timing_report.rpt
report_qor    > qor.rpt

# ---- Flip-flop count sanity check (expect ~262) --------------------
echo "---------------------------------------------"
echo "Flip-flop (register) count:"
sizeof_collection [all_registers -cells]
echo "---------------------------------------------"

# ---- Write netlist (name matches scan_insert.do) -------------------
change_names -rules verilog -hierarchy
write -format verilog -hierarchy -output aes128_netlist.v
write_sdc aes128.sdc

exit
