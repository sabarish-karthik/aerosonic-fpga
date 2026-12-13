# Aerosonic FPGA – LFM Chirp Generator (PYNQ-Z2 + MCP4922)

Generates a 20 kHz → 80 kHz linear-FM chirp (1.0 ms pulse, 100 ms PRI) on a PYNQ-Z2,
driving an MCP4922 SPI DAC from an autonomous DDS engine in the PL.

## Architecture
PS7 → `axi_param_ctrl` (AXI-Lite) → `mcp4922_tx` (DDS + SPI) → MCP4922 DAC, plus XADC channels.
See `docs/architecture.md` and `docs/register_map.md`.

## Wiring
MCP4922 SPI → PYNQ-Z2 Arduino header AR8/AR9/AR10 (V17/V18/T16). See `constraints/aerosonic.xdc`.

## Build
    vivado -mode batch -source scripts/build_project.tcl

## Deploy
Download `aerosonic_bd_wrapper.bit` + `.hwh` from Releases, copy to the board, then run `python3 sw/aerosonic.py`.

## Status / known issues
- `sw/load_test.py` and `sw/track5_start_server.py` are still on the board and will be added soon.
- Build Tcl still contains local paths; being made relative.
