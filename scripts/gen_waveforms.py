import numpy as np

def generate_mode_a():
    Fs = 1e6
    T = 1e-3
    f0 = 20e3
    f1 = 80e3
    N = int(Fs * T) # 1000 samples
    
    t = np.arange(N) / Fs
    k = (f1 - f0) / T
    phase = 2 * np.pi * (f0 * t + 0.5 * k * t**2)
    
    # 16-bit signed DAC samples
    signal = np.round(32767 * np.sin(phase)).astype(int)
    
    with open('/mnt/FPGA_DISK/sabarish/SIH26/lut_data/mode_a_chirp.mem', 'w') as f:
        for val in signal:
            # Convert to 16-bit hex (two's complement)
            hex_val = format(val & 0xFFFF, '04X')
            f.write(f'{hex_val}\n')
    print(f'Mode A generated: {N} samples')

def generate_mode_b():
    Fs = 1e6
    fc = 50e3
    barker = [1, 1, 1, 1, 1, -1, -1, 1, 1, -1, 1, -1, 1]
    chip_rate = 10e3
    samples_per_chip = int(Fs / chip_rate) # 100 samples
    N = len(barker) * samples_per_chip     # 1300 samples
    
    t = np.arange(N) / Fs
    carrier = np.sin(2 * np.pi * fc * t)
    
    signal = np.zeros(N)
    for i in range(N):
        chip_idx = i // samples_per_chip
        signal[i] = barker[chip_idx] * carrier[i]
        
    signal_int = np.round(32767 * signal).astype(int)
    
    with open('/mnt/FPGA_DISK/sabarish/SIH26/lut_data/mode_b_barker.mem', 'w') as f:
        for val in signal_int:
            hex_val = format(val & 0xFFFF, '04X')
            f.write(f'{hex_val}\n')
    print(f'Mode B generated: {N} samples')

if __name__ == '__main__':
    generate_mode_a()
    generate_mode_b()
