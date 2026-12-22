#set sdc_version 2.1
reset_design

# Nangate 45nm is slower than SAED32, and timing closure does not matter
# for scan insertion, so the period is relaxed to keep the report clean.
set PERIOD         5.0
set INPUT_DELAY    0.5
set OUTPUT_DELAY   0.5
set UNCERTAINTY    0.1
set MAX_TRANSITION 0.2
set MIN_IO_DELAY   0.1

## CLOCK ------------------------------------------------------------
create_clock -name "clk" -period $PERIOD [get_ports clk]
set_clock_uncertainty -setup $UNCERTAINTY [get_clocks clk]
set_clock_uncertainty -hold  $UNCERTAINTY [get_clocks clk]
set_clock_transition 0.05 [get_clocks clk]

## IN / OUT DELAYS --------------------------------------------------
set INPUTPORTS  [remove_from_collection [all_inputs] [get_ports clk]]
set OUTPUTPORTS [all_outputs]

set_input_delay  -clock "clk" -max $INPUT_DELAY  $INPUTPORTS
set_output_delay -clock "clk" -max $OUTPUT_DELAY $OUTPUTPORTS
set_input_delay  -clock "clk" -min $MIN_IO_DELAY $INPUTPORTS
set_output_delay -clock "clk" -min $MIN_IO_DELAY $OUTPUTPORTS

## DRIVING CELL / LOAD  (Nangate cell names: buffer BUF_X2, in A, out Z)
set REFLIB  NangateOpenCellLibrary_typical
set BUFFER  "BUF_X2"
set_driving_cell -library $REFLIB -lib_cell $BUFFER -pin "Z" $INPUTPORTS
set_load [expr 10 * [load_of $REFLIB/$BUFFER/A]] [all_outputs]

## DRC --------------------------------------------------------------
set_max_transition $MAX_TRANSITION [current_design]
set_max_fanout     20 [current_design]
