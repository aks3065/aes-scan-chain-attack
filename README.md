# Scan-Chain Side-Channel Attack on AES-128

**Recovering a full AES-128 key through Design-for-Test (DfT) scan infrastructure.**

This project demonstrates a classic but striking hardware-security result: the secret
key of an AES-128 hardware core can be extracted **entirely through its test (scan)
chain** — no physical probing, no cryptanalysis. It shows how scan-based DfT, which
exists to make chips testable, can become an attack surface if left unprotected.

The full flow is taken end to end on the real EDA toolchain:

```
Verilog RTL  →  synthesis (Synopsys Design Compiler)  →  scan insertion + ATPG (Siemens Tessent)
             →  gate-level simulation (Questa)  →  key reconstruction (Python)
```

---

## The result

The AES-128 core is loaded with the FIPS-197 known-answer key, run for one cycle, and
its 262-cell scan chain is shifted out. A Python script un-scrambles the scanned bits
using the scan-chain order report and recovers the key:

```
Recovered round-key register (rkey_reg):
  0x000102030405060708090a0b0c0d0e0f
Known loaded key:
  0x000102030405060708090a0b0c0d0e0f

>>> KEY RECOVERED - matches the loaded key. <<<
>>> The scan chain leaks the AES key: BREAKABLE. <<<
```

(Full output in [`results/key_recovery.txt`](results/key_recovery.txt).)

The same scan-inserted design reaches **100% stuck-at test coverage / 99.72% fault
coverage** under ATPG ([`results/stat_atpg.txt`](results/stat_atpg.txt)) — i.e. it is
simultaneously **fully testable and fully leaky**, which is exactly the tension this
project highlights.

---

## Why it works

After scan insertion, every flip-flop becomes a scan flip-flop and all 262 of them are
stitched into one shift register with `scan_en`, `SI_0` (scan-in) and `SO_0` (scan-out).
In **shift mode** the chain carries each flop's stored value out through `SO_0`, one bit
per clock.

The AES core keeps three key-bearing registers:

| Register     | Width | Role |
|--------------|-------|------|
| `state_reg`  | 128   | round data (intermediate cipher state) |
| `rkey_reg`   | 128   | **round-key register** (holds the key at round 0) |
| `round_reg`  | 4     | round counter |

The attack freezes the core one cycle after `start`, when `round_reg = 1` and
`rkey_reg` still holds **RK0 — the original AES key itself**. Shifting the chain out and
reordering the bits via the Tessent scan-cell report reconstructs the key directly.

> Note: capturing at a later round would hold a *later* round key, but the AES key
> schedule is fully invertible, so the key is still recoverable — which is why the
> round counter is also a sensitive signal.

---

## Repository layout

```
rtl/
  aes128.v               Iterative AES-128 encrypt core (one round/clock, on-the-fly key schedule)
sim/
  tb_aes128.v            Functional testbench (FIPS-197 known-answer test)
  tb_scan_attack.v       Attack testbench: run, then shift the scan chain out to scanout.txt
  clkbuf_stub.v          Minimal CLKBUF_X1 model (needed if your Nangate sim lib omits it)
dft/
  dc_nangate.tcl         Synthesis script (Nangate 45 nm)
  constraints_nangate.sdc
  Scan_Script.do         Tessent scan insertion
  ATPG_Script.do         Tessent stuck-at ATPG
attack/
  recover_key.py         Un-scrambles the scan dump and recovers the AES key
results/
  scan_cells_report.txt  Scan-chain order (position -> flip-flop)
  key_recovery.txt       Proof: recovered key == loaded key
  stat_atpg.txt          ATPG coverage report (100% / 99.72%)
```

---

## Reproducing it

**Tools:** Synopsys Design Compiler, Siemens Tessent, Questa (or any Verilog simulator),
Python 3. A Nangate 45 nm Open Cell Library (`.db` for DC, ATPG library for Tessent, and
Verilog sim models) is required but **not included** — it is a third-party library.

1. **Functional check** — simulate `rtl/aes128.v` with `sim/tb_aes128.v`; it must pass
   the FIPS-197 vector.
2. **Synthesis** — `dc_shell -f dft/dc_nangate.tcl` → gate-level netlist (`aes128_netlist.v`).
3. **Scan insertion** — `tessent -shell -dofile dft/Scan_Script.do` → scan-inserted
   netlist (`aes128_scan.v`) and `results/scan_cells_report.txt`.
4. **ATPG** (optional, for coverage) — `tessent -shell -dofile dft/ATPG_Script.do`.
5. **Attack simulation** — compile the Nangate sim models + `aes128_scan.v` +
   `sim/tb_scan_attack.v` in Questa and run; it writes `scanout.txt`.
6. **Recover the key** — place `scanout.txt` and `scan_cells_report.txt` next to the
   script and run:
   ```
   python3 attack/recover_key.py
   ```
   The script also has a `--selftest` mode that validates the logic on synthetic data.

---

## What this is (and is not)

This demonstrates the **baseline vulnerability** of an unprotected scan chain — a
well-known class of attack (Yang, Wu & Karri, 2004/2005). It is an educational,
end-to-end reproduction, not a novel attack. Countermeasures (secure scan design) are a
separate line of work and are intentionally **not** included here.

## Acknowledgements

The AES core's S-box, ShiftRows and MixColumns functions are adapted from the open-source
[secworks/aes](https://github.com/secworks/aes) core (BSD-2-Clause). All DfT scripts,
the attack testbench and the key-recovery tool are original to this project.

## License

MIT — see [LICENSE](LICENSE).
