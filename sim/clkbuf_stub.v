//======================================================================
// clkbuf_stub.v
// Simulation model for the Nangate clock-buffer cell CLKBUF_X1, which is
// missing from the reduced nand.v model set. A clock buffer is logically
// just a buffer (Z = A), so this model is functionally exact.
// Compile this alongside nand.v.
//======================================================================
module CLKBUF_X1 (A, Z);
  input  A;
  output Z;
  buf(Z, A);
  specify
    (A => Z) = (0.1, 0.1);
  endspecify
endmodule
