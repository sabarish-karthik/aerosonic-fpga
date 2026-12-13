# Aerosonic Project Master Document

## 1. Project Overview
**Goal:** Generate a Linear Frequency Modulation (LFM) chirp autonomously from a PYNQ-Z2 FPGA, outputting the waveform via SPI to an external Microchip MCP4922 DAC. In parallel, run a web-based dashboard (track5) on the board to monitor and control parameters.

**Chirp Specifications:**
*   **Sweep:** 20 kHz to 80 kHz
*   **Duration:** 1.0 ms active pulse
*   **Interval:** 100 ms quiet hold time (pulse repetition)

---

## 2. Hardware Setup & Wiring

### 2.1 Networking & Access
*   **PYNQ-Z2 IP Address:** `<PYNQ_IP>` (Subject to disconnects if Ethernet cable is bumped/board reboots)
*   **Primary Jump Server:** `rspc` (Hostname `<JUMP_HOST>`, User `<USER>`)
*   **Fallback Jump Server:** `rspc2` (`<JUMP_HOST>`, User `ubuntu`)

### 2.2 DAC (Microchip MCP4922) Wiring to PYNQ-Z2
The DAC is connected to the **Arduino Header** of the PYNQ-Z2.

| MCP4922 Pin | Name | PYNQ-Z2 Connection | FPGA Pin | Description |
| :--- | :--- | :--- | :--- | :--- |
| 1 | VDD | 3.3V | - | Power supply |
| 3 | /CS | Arduino AR8 | V17 | SPI Chip Select (Active Low) |
| 4 | SCK | Arduino AR9 | V18 | SPI Clock (16.66 MHz) |
| 5 | SDI | Arduino AR10 | T16 | SPI Data In |
| 8 | /LDAC | GND | - | Latch DAC (Tied low to update on /CS rising edge) |
| 9 | /SHDN | 3.3V | - | Shutdown (Tied high to keep active) |
| 12 | VSS | GND | - | Ground |
| 13 | VREFA | 3.3V | - | Reference Voltage (sets max output swing to 3.3V) |
| 14 | VOUTA | Scope CH1 Probe | - | Analog Waveform Output |

### 2.3 Oscilloscope Settings
To capture the 1ms LFM chirp pulse:
*   **Vertical:** 500 mV/div (AC Coupling)
*   **Horizontal:** 200 µs/div (Chirp spans exactly 5 horizontal divisions)
*   **Trigger Mode:** **Normal** (NOT Auto, as the 100ms quiet period will cause flickering/garbage in Auto mode)
*   **Trigger Source/Level:** CH1, Rising Edge, +200 mV
*   **Holdoff:** ~50–100 ms

---

## 3. Software & FPGA Architecture

### 3.1 Vivado Environment
*   **Project Path:** `<LOCAL_PATH>` (Accessible via WSL at `/mnt/c/...`)
*   **Top Wrapper:** `aerosonic_bd_wrapper.v`
*   **Constraints File:** `aerosonic.xdc`

### 3.2 Custom Hardware Module (`mcp4922_tx.v`)
To achieve the high-frequency chirp, Python bit-banging was abandoned (maxed at ~38 Hz) in favor of a **standalone autonomous Direct Digital Synthesis (DDS) engine** inside the FPGA:
*   Contains an internal **1024-entry sine ROM**.
*   Utilizes a **1 MHz sample strobe** (derived from a 100 MHz clock).
*   Includes a **Phase Accumulator** that linearly sweeps from 20 kHz to 80 kHz over 1 ms.
*   Contains a full SPI state machine transmitting 16-bit words (Mode 0,0) at 16.66 MHz.

### 3.3 PYNQ Deployment & Execution
*   **Deployment Directory on Board:** `/home/xilinx/jupyter_notebooks/SSS Payload/`
*   **Loading the Bitstream:**
    Must be executed with XRT environment variables set correctly:
    ```bash
    export XILINX_XRT=/usr
    /usr/local/share/pynq-venv/bin/python3 load_test.py
    ```
*   **Running the Dashboard:**
    Runs on port 9091 using Flask. 
    ```bash
    export XILINX_XRT=/usr
    source /usr/local/share/pynq-venv/bin/activate
    python track5_start_server.py
    ```
    *Note: Accessing the dashboard from the local PC requires an SSH tunnel (e.g., `ssh -L 9091:<PYNQ_IP>:9091 rspc`).*

---

## 4. Key Findings & Troubleshooting History

1.  **Pin Mapping Mix-up:** Initial designs incorrectly targeted the Pmod JA header. The user corrected this, confirming physical connections were made to Arduino headers AR8, AR9, and AR10. `aerosonic.xdc` was updated to reflect `V17`, `V18`, and `T16`.
2.  **Bit-Banging Limitations:** Python-based bit-banging `Arduino_IO` pins was tested to verify physical connectivity. While it successfully generated a 10 Hz square wave, benchmarks proved the maximum toggle rate was ~38 Hz. This necessitated the creation of the autonomous Verilog module.
3.  **Clock Domain / Pulse Width Issues:** Early iterations missed `dac_valid` pulses from a separate LUT module due to a 100 MHz vs 16.66 MHz clock domain mismatch. Moving the complete DDS architecture into a single module resolved timing gaps.
4.  **Network Fragility:** The connection to `<PYNQ_IP>` is unstable and drops frequently. Operations have to account for sudden board reboots or SSH connection losses.
5.  **Unresolved Output Issue:** Despite successful bitstream loading (`OVERLAY_LOADED_OK! Is loaded: True`) and the web server running, the final oscilloscope output did not reflect the LFM chirp. Probable remaining failure points to investigate:
    *   Physical connectivity issues (loose breadboard wires on AR8/9/10).
    *   Clock routing in the block design to the `mcp4922_tx` IP block.
    *   Scope ground loop or probe loading effects.
