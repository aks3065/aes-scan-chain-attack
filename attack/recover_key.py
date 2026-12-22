#!/usr/bin/env python3
"""
Step 5 - baseline scan-chain attack on the (unprotected) AES-128 core.

Given:
  * scan_cells_report.txt : Tessent `report_scan_cells` output (the chain order
                            that maps each chain position to a flip-flop).
  * scanout.txt           : the bits shifted out of SO_0 during the attack,
                            as one line of '0'/'1' (first bit shifted out first).

This script un-scrambles the scanned bits using the chain-order report, extracts
the round-key register (rkey_reg), and compares it to the known loaded key.
At the capture point (round_reg == 1) rkey_reg holds RK0, which *is* the
original AES key - so a match proves the key leaked through the scan chain.

Usage:
  python3 recover_key.py                      # uses scan_cells_report.txt + scanout.txt
  python3 recover_key.py <report> <scanout>   # explicit paths
  python3 recover_key.py --selftest           # generate a synthetic dump and recover it
"""

import re
import sys

# ---- The known values loaded by the testbench (FIPS-197 vector) -------------
KNOWN_KEY = 0x000102030405060708090a0b0c0d0e0f
KNOWN_PT  = 0x00112233445566778899aabbccddeeff
# At the capture point (just after start, round_reg == 1):
#   rkey_reg  = KNOWN_KEY            (RK0)
#   state_reg = KNOWN_PT ^ KNOWN_KEY (pre-round AddRoundKey)
#   round_reg = 1,  busy = 1,  done = 0
EXP_STATE = KNOWN_PT ^ KNOWN_KEY
EXP_ROUND = 1

NCELLS = 262   # numbered scan cells 0..261 (the lockup latch is not numbered)


def classify(pathname):
    """Map a flop's path name to (register, bit-index)."""
    name = pathname.lstrip('/')
    for reg, pat in (('state', r'state_reg_reg_(\d+)_'),
                     ('rkey',  r'rkey_reg_reg_(\d+)_'),
                     ('round', r'round_reg_reg_(\d+)_')):
        m = re.match(pat, name)
        if m:
            return reg, int(m.group(1))
    if name.startswith('busy'):
        return 'busy', 0
    if name.startswith('done'):
        return 'done', 0
    return None, None


def parse_report(path):
    """Return {cellno: (register, bit)} from a report_scan_cells file."""
    cells = {}
    row = re.compile(r'^\s*(\d+)\s+\S+\s+\S+\s+(\S+)\s')
    with open(path) as f:
        for line in f:
            m = row.match(line)
            if not m:
                continue                      # header / lockup (CellNo '-') lines
            cellno = int(m.group(1))
            reg, bit = classify(m.group(2))
            if reg:
                cells[cellno] = (reg, bit)
    return cells


def assemble(cell_values, cells, reg):
    """Rebuild a register's integer value from the per-cell bit values."""
    val = 0
    for cellno, (r, bit) in cells.items():
        if r == reg:
            val |= (cell_values[cellno] & 1) << bit
    return val


def recover(scanbits, cells):
    """
    Try the two possible chain directions (and slide over any extra captured
    bits) until the rebuilt rkey_reg equals the known key. Returns a dict of
    results, or None if nothing matched.
    """
    L = len(scanbits)
    for reverse in (False, True):
        seq = scanbits[::-1] if reverse else scanbits
        for start in range(0, L - NCELLS + 1):
            window = seq[start:start + NCELLS]
            # Hypothesis A: stream[i] = cell (261 - i)  (SO emits the tail first)
            # Hypothesis B: stream[i] = cell (i)
            for hypo in ('A', 'B'):
                cv = {}
                for i in range(NCELLS):
                    cn = (NCELLS - 1 - i) if hypo == 'A' else i
                    cv[cn] = window[i]
                rkey = assemble(cv, cells, 'rkey')
                if rkey == KNOWN_KEY:
                    return {
                        'rkey':  rkey,
                        'state': assemble(cv, cells, 'state'),
                        'round': assemble(cv, cells, 'round'),
                        'reverse': reverse, 'hypo': hypo, 'offset': start,
                    }
    return None


def read_scanbits(path):
    txt = open(path).read()
    bits = [int(c) for c in txt if c in '01']
    return bits


def make_synthetic(cells):
    """Build a 'perfect' scan-out stream from the known register values."""
    cv = {}
    for cellno, (reg, bit) in cells.items():
        if reg == 'rkey':
            cv[cellno] = (KNOWN_KEY >> bit) & 1
        elif reg == 'state':
            cv[cellno] = (EXP_STATE >> bit) & 1
        elif reg == 'round':
            cv[cellno] = (EXP_ROUND >> bit) & 1
        elif reg == 'busy':
            cv[cellno] = 1
        else:                       # done
            cv[cellno] = 0
    # emit in hypothesis-A order: stream[i] = cell(261 - i)
    return [cv[NCELLS - 1 - i] for i in range(NCELLS)]


def report(cells, result):
    print("=" * 60)
    if result is None:
        print("KEY NOT RECOVERED - no alignment matched the known key.")
        print("Check the scan-out capture (bit count / direction).")
        return 1
    rk = result['rkey']
    print("Recovered round-key register (rkey_reg):")
    print("  0x%032x" % rk)
    print("Known loaded key:")
    print("  0x%032x" % KNOWN_KEY)
    print()
    if rk == KNOWN_KEY:
        print(">>> KEY RECOVERED - matches the loaded key. <<<")
        print(">>> The scan chain leaks the AES key: BREAKABLE. <<<")
    print()
    print("Cross-check of the other registers at capture:")
    print("  state_reg = 0x%032x  (expect 0x%032x) %s"
          % (result['state'], EXP_STATE, "OK" if result['state'] == EXP_STATE else "??"))
    print("  round_reg = %d  (expect %d) %s"
          % (result['round'], EXP_ROUND, "OK" if result['round'] == EXP_ROUND else "??"))
    print("Chain alignment: reverse=%s hypothesis=%s offset=%d"
          % (result['reverse'], result['hypo'], result['offset']))
    print("=" * 60)
    return 0


def main(argv):
    if '--selftest' in argv:
        cells = parse_report('scan_cells_report.txt')
        bits = make_synthetic(cells)
        print("[selftest] generated a synthetic scan-out of %d bits" % len(bits))
        return report(cells, recover(bits, cells))

    report_path = argv[1] if len(argv) > 1 else 'scan_cells_report.txt'
    scan_path   = argv[2] if len(argv) > 2 else 'scanout.txt'
    cells = parse_report(report_path)
    print("Parsed %d scan cells from %s" % (len(cells), report_path))
    bits = read_scanbits(scan_path)
    print("Read %d captured bits from %s" % (len(bits), scan_path))
    return report(cells, recover(bits, cells))


if __name__ == '__main__':
    sys.exit(main(sys.argv))
