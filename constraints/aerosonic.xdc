# PYNQ-Z2 XDC for Aerosonic

# Arduino Header Pins for MCP4922 SPI DAC (AR8, AR9, AR10)
set_property -dict { PACKAGE_PIN V17   IOSTANDARD LVCMOS33 } [get_ports { spi_cs_n }]
set_property -dict { PACKAGE_PIN V18   IOSTANDARD LVCMOS33 } [get_ports { spi_sck }]
set_property -dict { PACKAGE_PIN T16   IOSTANDARD LVCMOS33 } [get_ports { spi_sdi }]

# Note: XADC Vaux pins (Arduino Analog Header A0-A5) are hard-wired in silicon 
# to their respective channels (Vaux1, 9, 6, 15, 5, 13) and do not require 
# physical digital IOSTANDARD or LOC constraints.
