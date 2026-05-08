module array_driver_5x5 (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [1:0]  work_mode,
    input  wire        carrier_in,      // 40kHz载波
    input  wire        dsb_in,          // DSB调制信号
    output reg  [24:0] array_output,    // 25路输出状态
    output reg         update_trigger   // 触发595更新
);

    // ============================================================
    // 载波边沿检测 (双边沿检测)
    // ============================================================
    reg carrier_r;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) carrier_r <= 1'b0;
        else        carrier_r <= carrier_in;
    end
    
    wire carrier_rising  = carrier_in & ~carrier_r;
    wire carrier_falling = ~carrier_in & carrier_r;
    
    // 【关键修改】：创建一个双边沿触发信号 (频率为80kHz)
    wire carrier_edge    = carrier_rising | carrier_falling; 

    // ============================================================
    // 输出控制逻辑
    // ============================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            array_output   <= 25'd0;
            update_trigger <= 1'b0;
        end
        else begin
            update_trigger <= 1'b0;  // 默认为低

            case (work_mode)
                // 模式0: 单换能器测试 (仅T25)
                2'b00: begin
                    // T25跟随carrier_in变化，其他为0
                    array_output <= {carrier_in, 24'd0}; 
                    if (carrier_edge) update_trigger <= 1'b1; // 双边沿触发
                end

                // 模式1: 5x5阵列同相
                2'b01: begin
                    // 所有25路都跟随carrier_in变化
                    array_output <= {25{carrier_in}};
                    if (carrier_edge) update_trigger <= 1'b1; // 双边沿触发
                end

                // 模式2: DSB调制 (内部1kHz)
                2'b10: begin
                    // 所有路跟随dsb_in波形变化
                    array_output <= {25{dsb_in}};
                    if (carrier_edge) update_trigger <= 1'b1; // 双边沿触发
                end

                // 模式3: DSB调制 (外部音频)
                2'b11: begin
                    array_output <= {25{dsb_in}};
                    if (carrier_edge) update_trigger <= 1'b1; // 双边沿触发
                end

                default: begin
                    array_output <= 25'd0;
                end
            endcase
        end
    end

endmodule