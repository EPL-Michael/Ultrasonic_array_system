module array_driver_5x5 (
    input  wire        clk,
    input  wire        rst_n,
    input  wire [1:0]  work_mode,
    input  wire        carrier_in,        // 40kHz载波
    input  wire        dsb_in,            // 模式10：内部1kHz调制
    input  wire        ext_audio_mod_in,  // 模式11：外部音频包络调制
    output reg  [24:0] array_output,
    output reg         update_trigger
);

    reg carrier_r;
    
        // 对 ext_audio_mod_in 打拍，提取边沿
    reg ext_audio_d1, ext_audio_d2;
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            ext_audio_d1 <= 1'b0;
            ext_audio_d2 <= 1'b0;
        end else begin
            ext_audio_d1 <= ext_audio_mod_in;
            ext_audio_d2 <= ext_audio_d1;
        end
    end
    
    // 只要前后状态不一致，说明产生了上升沿或下降沿
    wire ext_audio_edge = (ext_audio_d1 ^ ext_audio_d2);
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) carrier_r <= 1'b0;
        else        carrier_r <= carrier_in;
    end

    wire carrier_rising  = carrier_in & ~carrier_r;
    wire carrier_falling = ~carrier_in & carrier_r;
    wire carrier_edge    = carrier_rising | carrier_falling;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            array_output   <= 25'd0;
            update_trigger <= 1'b0;
        end
        else begin
            update_trigger <= 1'b0;

            case (work_mode)
                // 模式0：单路载波输出
                2'b00: begin
                    array_output <= {7'd0, carrier_in, 17'd0};
                    if (carrier_edge) update_trigger <= 1'b1;
                end

                // 模式1：25路同相载波
                2'b01: begin
                    array_output <= {25{carrier_in}};
                    if (carrier_edge) update_trigger <= 1'b1;
                end

                // 模式2：内部1kHz测试调制
                2'b10: begin
                    array_output <= {25{dsb_in}};
                    if (carrier_edge) update_trigger <= 1'b1;
                end

                // 模式3：外部ADC音频包络调制
//                2'b11: begin
//                    array_output <= {25{ext_audio_mod_in}};
//                    if (carrier_edge) update_trigger <= 1'b1;
//                end

//                default: begin
//                    array_output <= 25'd0;
//                end
                 2'b11: begin // 外部音频占空比调制模式
                    array_output <= {25{ext_audio_mod_in}}; 
            
            // 注意：这里必须是 ext_audio_edge！
            // 让 595 在高电平开始时刷新一次，在低电平开始时再刷新一次，这样才能表现出占空比！
                    if (ext_audio_edge) begin 
                        update_trigger <= 1'b1;
                    end else begin
                        update_trigger <= 1'b0;
                    end
                end
            endcase
        end
    end

endmodule