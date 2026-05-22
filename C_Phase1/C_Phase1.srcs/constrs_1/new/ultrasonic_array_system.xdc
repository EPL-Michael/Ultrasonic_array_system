# ============================================================
# XDC约束文件 - 超声阵列定向音频系统
# 目标器件: XC7A35T-FGG484 (或你的实际型号)
# ============================================================

# ------------------------------------------------------------
# 1. 系统时钟与复位
# ------------------------------------------------------------
# 50MHz系统时钟
set_property PACKAGE_PIN H16 [get_ports clk]
set_property IOSTANDARD LVCMOS33 [get_ports clk]
create_clock -period 20.000 -name sys_clk -waveform {0.000 10.000} [get_ports clk]

# 复位按键（低电平有效）
set_property PACKAGE_PIN R19 [get_ports rst_n]
set_property IOSTANDARD LVCMOS33 [get_ports rst_n]

# ------------------------------------------------------------
# 2. 按键输入
# ------------------------------------------------------------
# 模式切换按键（低电平有效）
set_property PACKAGE_PIN T19 [get_ports key_mode]
set_property IOSTANDARD LVCMOS33 [get_ports key_mode]

set_property PACKAGE_PIN J15 [get_ports key_phase]
set_property IOSTANDARD LVCMOS33 [get_ports key_phase]
set_property PACKAGE_PIN B19 [get_ports key_duty]
set_property IOSTANDARD LVCMOS33 [get_ports key_duty]

# ------------------------------------------------------------
# 3. 74HC595接口（4片并联）
# ------------------------------------------------------------
# 串行数据输出（4路独立）
set_property PACKAGE_PIN N18 [get_ports {sr_ser[0]}]
set_property PACKAGE_PIN P19 [get_ports {sr_ser[1]}]
set_property PACKAGE_PIN N17 [get_ports {sr_ser[2]}]
set_property PACKAGE_PIN P18 [get_ports {sr_ser[3]}]
set_property IOSTANDARD LVCMOS33 [get_ports {sr_ser[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {sr_ser[1]}]
set_property IOSTANDARD LVCMOS33 [get_ports {sr_ser[2]}]
set_property IOSTANDARD LVCMOS33 [get_ports {sr_ser[3]}]
set_property SLEW FAST [get_ports {sr_ser[0]}]
set_property SLEW FAST [get_ports {sr_ser[1]}]
set_property SLEW FAST [get_ports {sr_ser[2]}]
set_property SLEW FAST [get_ports {sr_ser[3]}]

# 移位时钟（4片共用，5MHz）
set_property PACKAGE_PIN N20 [get_ports sr_srclk]
set_property IOSTANDARD LVCMOS33 [get_ports sr_srclk]
set_property SLEW FAST [get_ports sr_srclk]

# 锁存时钟（4片共用）
set_property PACKAGE_PIN P20 [get_ports sr_rclk]
set_property IOSTANDARD LVCMOS33 [get_ports sr_rclk]
set_property SLEW FAST [get_ports sr_rclk]

# 输出使能（低电平有效，4片共用）
set_property PACKAGE_PIN T17 [get_ports sr_oe_n]
set_property IOSTANDARD LVCMOS33 [get_ports sr_oe_n]

# 移位寄存器清零（高电平有效，4片共用）
set_property PACKAGE_PIN R18 [get_ports sr_srclr_n]
set_property IOSTANDARD LVCMOS33 [get_ports sr_srclr_n]

# ------------------------------------------------------------
# 4. XCS7478 ADC接口
# ------------------------------------------------------------
# ADC片选（低电平有效）
set_property PACKAGE_PIN T20 [get_ports adc_cs_n]
set_property IOSTANDARD LVCMOS33 [get_ports adc_cs_n]

# ADC串行时钟
set_property PACKAGE_PIN U20 [get_ports adc_sclk]
set_property IOSTANDARD LVCMOS33 [get_ports adc_sclk]
set_property SLEW FAST [get_ports adc_sclk]

# ADC串行数据输入
set_property PACKAGE_PIN V20 [get_ports adc_sdata]
set_property IOSTANDARD LVCMOS33 [get_ports adc_sdata]
set_property PULLDOWN true [get_ports adc_sdata]

# ------------------------------------------------------------
# 5. 状态指示LED
# ------------------------------------------------------------
# 工作模式LED（2位）
set_property PACKAGE_PIN G14 [get_ports {mode_led[0]}]
set_property PACKAGE_PIN C20 [get_ports {mode_led[1]}]
set_property IOSTANDARD LVCMOS33 [get_ports {mode_led[0]}]
set_property IOSTANDARD LVCMOS33 [get_ports {mode_led[1]}]

# ------------------------------------------------------------
# 6. 时序约束
# ------------------------------------------------------------
# 595接口时序（5MHz SRCLK）
set_output_delay -clock sys_clk -max 2.000 [get_ports sr_ser*]
set_output_delay -clock sys_clk -min 0.000 [get_ports sr_ser*]
set_output_delay -clock sys_clk -max 2.000 [get_ports sr_srclk]
set_output_delay -clock sys_clk -min 0.000 [get_ports sr_srclk]
set_output_delay -clock sys_clk -max 2.000 [get_ports sr_rclk]
set_output_delay -clock sys_clk -min 0.000 [get_ports sr_rclk]

# ADC接口时序
set_output_delay -clock sys_clk -max 5.000 [get_ports adc_cs_n]
set_output_delay -clock sys_clk -min 0.000 [get_ports adc_cs_n]
set_output_delay -clock sys_clk -max 5.000 [get_ports adc_sclk]
set_output_delay -clock sys_clk -min 0.000 [get_ports adc_sclk]
set_input_delay -clock sys_clk -max 10.000 [get_ports adc_sdata]
set_input_delay -clock sys_clk -min 0.000 [get_ports adc_sdata]

# 按键输入去抖（放宽约束）
set_input_delay -clock sys_clk -max 50.000 [get_ports key_mode]
set_input_delay -clock sys_clk -min 0.000 [get_ports key_mode]
set_input_delay -clock sys_clk -max 50.000 [get_ports rst_n]
set_input_delay -clock sys_clk -min 0.000 [get_ports rst_n]

# LED输出（放宽约束）
set_output_delay -clock sys_clk -max 20.000 [get_ports mode_led*]
set_output_delay -clock sys_clk -min 0.000 [get_ports mode_led*]

# ------------------------------------------------------------
# 7. 其他约束
# ------------------------------------------------------------
# 禁止某些路径的时序检查（如果需要）
# set_false_path -from [get_ports rst_n]
# set_false_path -from [get_ports key_mode]
# set_false_path -to [get_ports mode_led*]

# 设置驱动强度
set_property DRIVE 8 [get_ports sr_ser*]
set_property DRIVE 8 [get_ports sr_srclk]
set_property DRIVE 8 [get_ports sr_rclk]
set_property DRIVE 8 [get_ports adc_sclk]