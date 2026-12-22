
## Set global variables and paths

# Path to gate-level netlist
set NETLIST_PATH "aes128_netlist.v"

# Path to cell library (MDT file)
set CELL_LIB_PATH "Nandgate.tcelllib"

# Path to save reports
set REPORT_DIR "dft_reports"
file mkdir $REPORT_DIR

# Path to save ATPG-related files
set ATPG_DIR "${REPORT_DIR}/ATPG"
file mkdir $ATPG_DIR

# Path to save the final output design
set OUTPUT_NETLIST_PATH "aes128_scan.v"

# Scan chain configuration
#set CHAIN_LENGTH 223
#set CHAIN_COUNT 3

# Set DFT context
set_context dft -scan

# Read gate-level netlist
if {![file exists $NETLIST_PATH]} {
    puts "Error: Gate-level netlist '$NETLIST_PATH' not found!"
    exit 1
}
read_verilog $NETLIST_PATH

# Read cell library
if {![file exists $CELL_LIB_PATH]} {
    puts "Error: Cell library '$CELL_LIB_PATH' not found!"
    exit 1
}
read_cell_library $CELL_LIB_PATH

# Set current design
set_current_design

# Set design Level
set_design_level top

# Analyze control signals for DFT
analyze_control_signals -auto

# Check design rules for DFT
check_design_rules

# Configure scan insertion options
set_scan_insertion_options -si_port_format "SI_%d"
set_scan_insertion_options -so_port_format "SO_%d"

# Add internal scan mode
#add_scan_mode int_mode -type internal \
    #-single_power_domain_chains on

add_scan_mode int_mode -type internal -chain_count 1

# Analyze scan chains
analyze_scan_chains

# Insert test logic
insert_test_logic -write_in_tsdb on

# Write ATPG setup files
write_atpg_setup aes128_scan
#write_atpg_setup aes128_scan -replace

# Write SCANDEF file
write_scan_order aes128_scan_chain_order.def
#write_scan_order aes128_scan_chain_order.def -replace

# Generate reports
report_scan_elements > "${REPORT_DIR}/scan_elements_report.txt"
report_scan_chains > "${REPORT_DIR}/scan_chains_report.txt"
report_scan_cells > "${REPORT_DIR}/scan_cells_report.txt"
report_scan_enable > "${REPORT_DIR}/scan_enable_report.txt"
# Write final design
write_design -output_file $OUTPUT_NETLIST_PATH
#write_design -output_file $OUTPUT_NETLIST_PATH -replace
#set_system_mode setup

#exit
puts "DFT scan insertion completed successfully!"
open_visualizer

