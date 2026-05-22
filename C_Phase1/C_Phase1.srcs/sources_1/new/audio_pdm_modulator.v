module audio_pdm_modulator (
    input  wire       clk,             // 50MHz 系统时钟
    input  wire       rst_n,
    input  wire       audio_valid,     // ADC采样有效信号
    input  wire [7:0] audio_in,        // ADC原始输入
    input  wire       carrier_in,      // 废弃不用，内部自行生成40k
    output reg        mod_out
);

    // ---------------------------------------------------------
    // 1. 自动直流(DC)跟踪 (寻找麦克风的真实静音中点，约等于128)
    // ---------------------------------------------------------
    reg [17:0] dc_sum; 
    wire [7:0] dc_val = dc_sum[17:10]; 

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            dc_sum <= 18'd32768;       // 初始化为 128 << 10
        end 
        else if (audio_valid) begin
            dc_sum <= dc_sum - dc_sum[17:10] + audio_in;
        end
    end

    // ---------------------------------------------------------
    // 2. 真正的双边带调幅 (DSB-AM) 映射
    // ---------------------------------------------------------
    reg [10:0] high_time;
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            high_time <= 11'd625;      // 默认 50% 占空比 (1250的一半)
        end
        else if (audio_valid) begin
            // 当音频波形处于正半周 (大于中点)
            if (audio_in >= dc_val) begin
                if ((audio_in - dc_val) < 8'd3) // 死区：过滤 +/- 3以内的微小底噪
                    high_time <= 11'd625;
                else
                    // 625 + (差值 * 3倍增益)
                    high_time <= 11'd625 + ((audio_in - dc_val) * 2'd3); 
            end 
            // 当音频波形处于负半周 (小于中点)
            else begin
                if ((dc_val - audio_in) < 8'd3) // 死区：过滤微小底噪
                    high_time <= 11'd625;
                else
                    // 625 - (差值 * 3倍增益)
                    high_time <= 11'd625 - ((dc_val - audio_in) * 2'd3); 
            end
        end
    end

    // ---------------------------------------------------------
    // 3. 产生变占空比的 40kHz PWM 信号
    // ---------------------------------------------------------
    reg [10:0] cnt_40k;
    
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cnt_40k <= 11'd0;
            mod_out <= 1'b0;
        end
        else begin
            // 计满 1249 归零 (1250个周期 = 40kHz)
            if (cnt_40k >= 11'd1249)
                cnt_40k <= 11'd0;
            else
                cnt_40k <= cnt_40k + 1'b1;
            
            // 占空比输出
            mod_out <= (cnt_40k < high_time);
        end
    end

endmodule