# AXI-Lite Register Map (axi_param_ctrl)

| Offset | Name          | Description                                 |
|--------|---------------|---------------------------------------------|
| 0x00   | pri_a         | Pulse repetition interval, mode A           |
| 0x04   | pri_b         | Pulse repetition interval, mode B           |
| 0x08   | lfm_start_inc | DDS phase increment at chirp start          |
| 0x0C   | lfm_step      | Phase-increment step per update             |
| 0x10   | lfm_duration  | Chirp length                                |
| 0x14   | commit        | Write 1 to copy shadow registers to active  |
