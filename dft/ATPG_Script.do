set_context patterns -scan
read_verilog aes128_scan.v
read_cell_library Nandgate.tcelllib
set_current_design aes128
dofile aes128_scan.dofile
tessent_scan_setup int_mode
set_system_mode analysis
report_scan_chains
set_fault_type stuck
add_faults -all
create_patterns
report_clocks > clocks.txt
report_input_constraints > constraints.txt
report_statistics -detailed_analysis > stat_detail.txt
write_faults au_faults.txt -class AU -replace
report_statistics > stat_atpg.txt
write_patterns aes128_patterns_ascii -ascii -replace
puts "ATPG completed successfully!"
open_visualizer




#_______________________________________________________________________



# ---- Optional: random-pattern fault simulation (reference) ----------
# Run the setup dofile to configure scan environment
#dofile  aes128_scan.dofile
# Set the fault type (e.g., stuck, transition, etc.)
#set_fault_type stuck
# Add all detectable faults to the fault list
#add_faults -all
# Generate ATPG patterns
#create_patterns -auto
# write_faults AU.txt -class AU -replace
# write_patterns aes128_patterns_stil -stil -parallel -replace
#set_system_mode analysis
#set_random_patterns 50000
#add_faults -all
#read_patterns ./aes128_patterns_ascii
#simulate_patterns -source random
#report_faults > faults.txt
#report_statistics > stat_random.txt
#write_patterns aes128_patterns_ascii_random -ascii -replace
#puts "ATPG process and Fault Simulation completed successfully!"
#exit
