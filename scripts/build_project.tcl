set proj_dir "/mnt/FPGA_DISK/sabarish/SIH26/aerosonic_local/vivado_project_2024_1"
puts "=== Cleaning old build dir $proj_dir ==="
file delete -force $proj_dir

puts "=== Creating project aerosonic ==="
create_project aerosonic $proj_dir -part xc7z020clg400-1

puts "=== Adding HDL source files ==="
add_files [glob /mnt/FPGA_DISK/sabarish/SIH26/aerosonic_local/hdl/*.v]

puts "=== Adding Block Design ==="
add_files /mnt/FPGA_DISK/sabarish/SIH26/aerosonic_local/aerosonic.srcs/sources_1/bd/aerosonic_bd/aerosonic_bd.bd

puts "=== Adding Constraints ==="
add_files -fileset constrs_1 /mnt/FPGA_DISK/sabarish/SIH26/aerosonic_local/aerosonic.xdc

update_compile_order -fileset sources_1

puts "=== Opening Block Design ==="
open_bd_design [get_files aerosonic_bd.bd]

puts "=== Upgrading IPs to 2024.1 ==="
catch { upgrade_ip [get_ips *] }

puts "=== Updating Module References for RTL blocks ==="
catch { update_module_reference aerosonic_bd_mcp4922_tx_0_0 }
catch { update_module_reference aerosonic_bd_axi_param_ctrl_0_0 }

puts "=== Connecting parameter nets ==="
connect_bd_net [get_bd_pins axi_param_ctrl_0/lfm_start_inc] [get_bd_pins mcp4922_tx_0/param_start_inc]
connect_bd_net [get_bd_pins axi_param_ctrl_0/lfm_step] [get_bd_pins mcp4922_tx_0/param_freq_step]
connect_bd_net [get_bd_pins axi_param_ctrl_0/lfm_duration] [get_bd_pins mcp4922_tx_0/param_chirp_samples]
connect_bd_net [get_bd_pins axi_param_ctrl_0/pri_a] [get_bd_pins mcp4922_tx_0/param_hold_samples]

puts "=== Validating and Saving BD ==="
validate_bd_design
save_bd_design

puts "=== Creating Top Wrapper ==="
set wrapper_path [make_wrapper -files [get_files aerosonic_bd.bd] -top]
add_files -norecurse $wrapper_path
update_compile_order -fileset sources_1
set_property top aerosonic_bd_wrapper [current_fileset]
update_compile_order -fileset sources_1

puts "=== Generating BD Output Products ==="
generate_target all [get_files aerosonic_bd.bd]

puts "=== Launching Implementation to write_bitstream (jobs 8) ==="
launch_runs impl_1 -to_step write_bitstream -jobs 8
wait_on_run impl_1

set run_status [get_property STATUS [get_runs impl_1]]
puts "IMPL_1 STATUS: $run_status"

if {$run_status == "write_bitstream Complete!"} {
    puts "VIVADO_BUILD_SUCCESS"
} else {
    puts "VIVADO_BUILD_FAILED"
}
