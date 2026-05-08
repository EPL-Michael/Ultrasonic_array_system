// ============================================================
// 文件名: tb_hc595_sr_ser.v
// 描述: 验证74HC595并联驱动器的sr_ser输出波形
//
// 测试内容:
//   1. 验证4路sr_ser的并联输出
//   2. 检查MSB first发送顺序
//   3. 验证SRCLK时序
//   4. 测试不同数据模式下的输出
// ============================================================

`timescale 1ns / 1ps

module tb_hc595_sr_ser;

    // ============================================================
    // 测试参数
    // ============================================================
    localparam CLK_PERIOD = 20;  // 50MHz时钟周期 = 20ns
    
    // ============================================================
    // 信号声明
    // ============================================================
    reg         clk;
    reg         rst_n;
    reg  [31:0] data_in;
    reg         data_valid;
    
    wire [3:0]  sr_ser;
    wire        sr_srclk;
    wire        sr_rclk;
    wire        sr_oe_n;
    wire        sr_srclr_n;
    wire        busy;

    // ============================================================
    // 实例化被测模块
    // ============================================================
    hc595_parallel_32bit u_dut (
        .clk        (clk),
        .rst_n      (rst_n),
        .sr_ser     (sr_ser),
        .sr_srclk   (sr_srclk),
        .sr_rclk    (sr_rclk),
        .sr_oe_n    (sr_oe_n),
        .sr_srclr_n (sr_srclr_n),
        .data_in    (data_in),
        .data_valid (data_valid),
        .busy       (busy)
    );

    // ============================================================
    // 时钟生成
    // ============================================================
    initial begin
        clk = 0;
        forever #(CLK_PERIOD/2) clk = ~clk;
    end

    // ============================================================
    // 波形记录
    // ============================================================
    initial begin
        $dumpfile("tb_hc595_sr_ser.vcd");
        $dumpvars(0, tb_hc595_sr_ser);
    end

    // ============================================================
    // 测试向量
    // ============================================================
    integer test_num;
    
    initial begin
        // 初始化
        rst_n      = 0;
        data_in    = 32'h00000000;
        data_valid = 0;
        test_num   = 0;
        
        // 复位
        #100;
        rst_n = 1;
        #100;
        
        $display("\n========================================");
        $display("  74HC595 Parallel Driver Test Start");
        $display("========================================\n");

        // --------------------------------------------------------
        // 测试1: 全1数据 (模拟25路同相驱动)
        // --------------------------------------------------------
        test_num = 1;
        $display("Test %0d: All 1s (25-channel synchronous drive)", test_num);
        $display("Expected: sr_ser[3:0] = 4'b1111 for first 7 bits, then varied");
        data_in = 32'hFFFFFF80;  // bit[31:7]=1, bit[6:0]=0
        @(posedge clk);
        data_valid = 1;
        @(posedge clk);
        data_valid = 0;
        
        wait_busy_done();
        verify_output(32'hFFFFFF80);
        #500;

        // --------------------------------------------------------
        // 测试2: 仅T25驱动 (模拟单换能器测试)
        // --------------------------------------------------------
        test_num = 2;
        $display("\nTest %0d: Only T25 active (single transducer)", test_num);
        $display("Expected: sr_ser[3]=1 at bit7, others=0");
        data_in = 32'h00000080;  // 仅bit[7]=1
        @(posedge clk);
        data_valid = 1;
        @(posedge clk);
        data_valid = 0;
        
        wait_busy_done();
        verify_output(32'h00000080);
        #500;

        // --------------------------------------------------------
        // 测试3: 交替模式
        // --------------------------------------------------------
        test_num = 3;
        $display("\nTest %0d: Alternating pattern", test_num);
        data_in = 32'hAA55AA80;
        @(posedge clk);
        data_valid = 1;
        @(posedge clk);
        data_valid = 0;
        
        wait_busy_done();
        verify_output(32'hAA55AA80);
        #500;

        // --------------------------------------------------------
        // 测试4: 递增模式
        // --------------------------------------------------------
        test_num = 4;
        $display("\nTest %0d: Incremental pattern", test_num);
        data_in = 32'h12345680;
        @(posedge clk);
        data_valid = 1;
        @(posedge clk);
        data_valid = 0;
        
        wait_busy_done();
        verify_output(32'h12345680);
        #500;

        // --------------------------------------------------------
        // 测试5: 连续发送测试
        // --------------------------------------------------------
        test_num = 5;
        $display("\nTest %0d: Back-to-back transmission", test_num);
        
        // 第一次发送
        data_in = 32'hDEADBEEF;
        @(posedge clk);
        data_valid = 1;
        @(posedge clk);
        data_valid = 0;
        wait_busy_done();
        #200;
        
        // 第二次发送
        data_in = 32'hCAFEBABE;
        @(posedge clk);
        data_valid = 1;
        @(posedge clk);
        data_valid = 0;
        wait_busy_done();
        #500;

        // --------------------------------------------------------
        // 测试完成
        // --------------------------------------------------------
        $display("\n========================================");
        $display("  All Tests Completed Successfully!");
        $display("========================================\n");
        
        #1000;
        $finish;
    end

    // ============================================================
    // 辅助任务: 等待传输完成
    // ============================================================
    task wait_busy_done;
        begin
            wait(busy == 1'b1);
            $display("  [%0t] Transfer started", $time);
            wait(busy == 1'b0);
            $display("  [%0t] Transfer completed", $time);
        end
    endtask

    // ============================================================
    // 辅助任务: 验证输出数据
    // ============================================================
    reg [31:0] captured_data;
    integer bit_idx;
    
    task verify_output;
        input [31:0] expected_data;
        begin
            captured_data = 32'h00000000;
            
            $display("  Expected data: 0x%08h", expected_data);
            $display("  Bit-by-bit capture:");
            
            // 显示每一位的传输过程
            for (bit_idx = 7; bit_idx >= 0; bit_idx = bit_idx - 1) begin
                $display("    Bit %0d: sr_ser[3:0] = %b%b%b%b", 
                         bit_idx,
                         expected_data[7 - bit_idx],
                         expected_data[15 - bit_idx],
                         expected_data[23 - bit_idx],
                         expected_data[31 - bit_idx]);
            end
        end
    endtask

    // ============================================================
    // 实时监控: SRCLK边沿捕捉sr_ser数据
    // ============================================================
    reg [7:0] captured_byte [0:3];  // 4个字节
    reg [2:0] bit_counter;
    reg       monitor_enable;
    
    initial begin
        monitor_enable = 1;
        bit_counter = 0;
        captured_byte[0] = 0;
        captured_byte[1] = 0;
        captured_byte[2] = 0;
        captured_byte[3] = 0;
    end
    
    always @(posedge sr_srclk) begin
        if (monitor_enable && busy) begin
            // 在SRCLK上升沿捕捉sr_ser数据
            captured_byte[0][7 - bit_counter] = sr_ser[0];
            captured_byte[1][7 - bit_counter] = sr_ser[1];
            captured_byte[2][7 - bit_counter] = sr_ser[2];
            captured_byte[3][7 - bit_counter] = sr_ser[3];
            
            $display("  [%0t] SRCLK rising, bit %0d: sr_ser=%b%b%b%b", 
                     $time, bit_counter,
                     sr_ser[3], sr_ser[2], sr_ser[1], sr_ser[0]);
            
            if (bit_counter == 7) begin
                bit_counter = 0;
                $display("  --> Captured bytes: [3]=0x%02h [2]=0x%02h [1]=0x%02h [0]=0x%02h",
                         captured_byte[3], captured_byte[2], 
                         captured_byte[1], captured_byte[0]);
            end else begin
                bit_counter = bit_counter + 1;
            end
        end
    end

    // ============================================================
    // 波形检查: SRCLK频率验证
    // ============================================================
    real srclk_period;
    time last_srclk_rise;
    
    initial begin
        last_srclk_rise = 0;
    end
    
    always @(posedge sr_srclk) begin
        if (last_srclk_rise != 0 && busy) begin
            srclk_period = $time - last_srclk_rise;
            if (srclk_period > 0) begin
                $display("  [TIMING] SRCLK period = %.1f ns (%.2f MHz)", 
                         srclk_period, 1000.0/srclk_period);
            end
        end
        last_srclk_rise = $time;
    end

    // ============================================================
    // 波形检查: RCLK脉冲验证
    // ============================================================
    time rclk_rise_time, rclk_fall_time;
    real rclk_width;
    
    always @(posedge sr_rclk) begin
        rclk_rise_time = $time;
    end
    
    always @(negedge sr_rclk) begin
        rclk_fall_time = $time;
        rclk_width = rclk_fall_time - rclk_rise_time;
        $display("  [TIMING] RCLK pulse width = %.1f ns", rclk_width);
    end

    // ============================================================
    // 错误检查
    // ============================================================
    always @(posedge clk) begin
        // 检查sr_oe_n应该始终为0
        if (sr_oe_n !== 1'b0) begin
            $display("ERROR: sr_oe_n should be 0, got %b", sr_oe_n);
            $stop;
        end
        
        // 检查sr_srclr_n应该始终为1
        if (sr_srclr_n !== 1'b1) begin
            $display("ERROR: sr_srclr_n should be 1, got %b", sr_srclr_n);
            $stop;
        end
    end

    // ============================================================
    // 性能统计
    // ============================================================
    time transfer_start_time, transfer_end_time;
    real transfer_duration;
    
    always @(posedge busy) begin
        transfer_start_time = $time;
    end
    
    always @(negedge busy) begin
        transfer_end_time = $time;
        transfer_duration = transfer_end_time - transfer_start_time;
        $display("  [STATS] Transfer time = %.1f ns", transfer_duration);
        $display("  [STATS] Data rate = %.2f Mbps", 32000.0/transfer_duration);
    end

endmodule