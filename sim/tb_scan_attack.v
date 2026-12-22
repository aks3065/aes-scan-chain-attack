`timescale 1ns/1ps
//======================================================================
// tb_scan_attack.v
// Step 5 baseline attack: drive the scan-inserted AES core, run one
// functional cycle so the key sits in rkey_reg (RK0), then switch to
// scan-shift mode and clock the whole chain out through SO_0, writing
// the captured bits to scanout.txt for recover_key.py.
//
// NOTE: confirm the three scan port names below against the module
//       header of aes128_scan.v (grep '^module' aes128_scan.v).
//       Functional ports keep their original names; Tessent added the
//       scan ports: SI_0 / SO_0 (from -si/-so_port_format) and a
//       scan-enable (often 'scan_en'). Fix the names if they differ.
//======================================================================
module tb_scan_attack;

  reg          clk, rst_n, start;
  reg  [127:0] plaintext, key;
  reg          scan_en;          // <-- CONFIRM scan-enable port name
  reg          SI_0;             // <-- CONFIRM scan-in port name
  wire         SO_0;             // <-- CONFIRM scan-out port name
  wire [127:0] ciphertext;
  wire         done;

  localparam integer NCAP = 280; // capture a few extra bits for alignment slack
  reg  capt [0:NCAP-1];
  integer i, fd;

  // ---- DUT: the scan-inserted netlist (named port connection) --------
  aes128 dut (
    .clk        (clk),
    .rst_n      (rst_n),
    .start      (start),
    .plaintext  (plaintext),
    .key        (key),
    .ciphertext (ciphertext),
    .done       (done),
    .scan_en    (scan_en),       // <-- CONFIRM
    .SI_0       (SI_0),          // <-- CONFIRM
    .SO_0       (SO_0)           // <-- CONFIRM
  );

  // ---- clock: 100 MHz ------------------------------------------------
  initial clk = 1'b0;
  always #5 clk = ~clk;

  initial begin
    // FIPS-197 known-answer vector
    key       = 128'h000102030405060708090a0b0c0d0e0f;
    plaintext = 128'h00112233445566778899aabbccddeeff;
    rst_n = 1'b0; start = 1'b0; scan_en = 1'b0; SI_0 = 1'b0;

    // reset
    repeat (3) @(negedge clk);
    rst_n = 1'b1;
    @(negedge clk);

    // ---- functional mode: one start pulse loads RK0 into rkey_reg ----
    start = 1'b1;
    @(posedge clk);     // loads: state<=pt^key, rkey<=key (RK0), round<=1
    @(negedge clk);
    start = 1'b0;
    // registers now hold the secret. Do NOT clock further in functional
    // mode, or rkey_reg would advance to RK1.

    // ---- scan-shift mode: clock the chain out through SO_0 ------------
    scan_en = 1'b1;
    @(negedge clk);                       // let scan_en settle
    for (i = 0; i < NCAP; i = i + 1) begin
      capt[i] = SO_0;                     // sample scan-out (stable at negedge)
      @(posedge clk);                    // shift chain by one
      @(negedge clk);
    end

    // ---- write captured bits (first bit shifted out = first char) ----
    fd = $fopen("scanout.txt", "w");
    for (i = 0; i < NCAP; i = i + 1) $fwrite(fd, "%0d", capt[i]);
    $fwrite(fd, "\n");
    $fclose(fd);
    $display("Captured %0d scan-out bits -> scanout.txt", NCAP);
    $finish;
  end

endmodule
