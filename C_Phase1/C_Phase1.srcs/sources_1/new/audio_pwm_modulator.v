module audio_pwm_modulator (
    input  wire       clk,
    input  wire       rst_n,

    input  wire       audio_valid,
    input  wire [7:0] audio_in,
    input  wire       carrier_in,
    output reg        mod_out
);

    // ----------------------------------------------------------
    // 锁存并平滑音频样本
    // ----------------------------------------------------------
    reg [7:0] audio_sample;
    reg [8:0] avg_sum;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            audio_sample <= 8'd128;
        end
        else if (audio_valid) begin
            avg_sum = audio_sample + audio_in;
            audio_sample <= avg_sum[8:1];   // 一阶平均平滑
        end
    end

    // ----------------------------------------------------------
    // 包络提取 + 死区 + 缩小增益
    // ----------------------------------------------------------
    reg [7:0] diff;
    reg [7:0] envelope;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            diff     <= 8'd0;
            envelope <= 8'd0;
        end
        else begin
            if (audio_sample >= 8'd128)
                diff <= audio_sample - 8'd128;
            else
                diff <= 8'd128 - audio_sample;

            // 死区抑制底噪，小于4直接归零
            if (diff < 8'd4)
                envelope <= 8'd0;
            else
                envelope <= diff >> 2;  // 增益降低到1/4，抑制啸叫
        end
    end

    // ----------------------------------------------------------
    // 8bit PWM
    // ----------------------------------------------------------
    reg [7:0] pwm_cnt;
    wire pwm_gate;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            pwm_cnt <= 8'd0;
        else
            pwm_cnt <= pwm_cnt + 1'b1;
    end

    assign pwm_gate = (pwm_cnt < envelope) ? 1'b1 : 1'b0;

    // ----------------------------------------------------------
    // 最终输出
    // ----------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            mod_out <= 1'b0;
        else
            mod_out <= carrier_in & pwm_gate;
    end

endmodule