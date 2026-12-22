//======================================================================
// tb_aes128.v
// Testbench for the Case-1 AES-128 encrypt core.
// Checks the FIPS-197 known-answer vector.
//======================================================================
`timescale 1ns/1ps
`default_nettype none

module tb_aes128;

  reg          clk = 0;
  reg          rst_n;
  reg          start;
  reg  [127:0] plaintext;
  reg  [127:0] key;
  wire [127:0] ciphertext;
  wire         done;

  // 100 MHz clock
  always #5 clk = ~clk;

  aes128 dut(
    .clk(clk), .rst_n(rst_n), .start(start),
    .plaintext(plaintext), .key(key),
    .ciphertext(ciphertext), .done(done)
  );

  integer i;

  initial begin
    $dumpfile("tb_aes128.vcd");
    $dumpvars(0, tb_aes128);

    // FIPS-197 Appendix C.1 vector
    key       = 128'h000102030405060708090a0b0c0d0e0f;
    plaintext = 128'h00112233445566778899aabbccddeeff;

    // Reset
    rst_n = 0; start = 0;
    repeat (3) @(posedge clk);
    rst_n = 1;
    @(posedge clk);

    // Start one encryption
    start = 1; @(posedge clk);
    start = 0;

    // Wait for done
    wait (done);
    @(posedge clk);

    $display("Key        = %032h", key);
    $display("Plaintext  = %032h", plaintext);
    $display("Ciphertext = %032h", ciphertext);
    $display("Expected   = 69c4e0d86a7b0430d8cdb78070b4c55a");

    if (ciphertext === 128'h69c4e0d86a7b0430d8cdb78070b4c55a)
      $display("*** PASS: FIPS-197 vector matches.");
    else
      $display("*** FAIL: ciphertext does not match.");

    repeat (4) @(posedge clk);
    $finish;
  end

endmodule
`default_nettype wire
