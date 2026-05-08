// ============================================================
// 文件名: dsb_modulator_1k.v
// 描述: DSB-AM调制器
//   - enable=1: 使用内部1kHz正弦LUT
//   - enable=0: 使用外部audio_in(任务4)
//
// DSB调制逻辑:
//   mod > 128: dsb_out = carrier_in  (正半周，同相)
//   mod < 128: dsb_out = ~carrier_in (负半周，反相)
//   mod = 128: dsb_out = 0           (过零点，静音)
// ============================================================

module dsb_modulator_1k (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       enable,       // 1=内部1kHz, 0=外部audio_in
    input  wire       carrier_in,   // 40kHz载波
    input  wire [7:0] audio_in,     // 外部音频数据(0~255，128为零点)
    output reg        dsb_out       // DSB调制输出
);

    // ----------------------------------------------------------
    // 1kHz正弦LUT(128点，一个完整周期)
    // lut[i] = 128 + round(127 * sin(2π*i/128))
    // ----------------------------------------------------------
    reg [7:0] sine_lut [0:127];

    initial begin
        sine_lut[0]  =8'd128; sine_lut[1]  =8'd134; sine_lut[2]  =8'd140;
        sine_lut[3]  =8'd146; sine_lut[4]  =8'd152; sine_lut[5]  =8'd158;
        sine_lut[6]  =8'd165; sine_lut[7]  =8'd170; sine_lut[8]  =8'd176;
        sine_lut[9]  =8'd182; sine_lut[10] =8'd188; sine_lut[11] =8'd193;
        sine_lut[12] =8'd198; sine_lut[13] =8'd203; sine_lut[14] =8'd208;
        sine_lut[15] =8'd213; sine_lut[16] =8'd218; sine_lut[17] =8'd222;
        sine_lut[18] =8'd226; sine_lut[19] =8'd230; sine_lut[20] =8'd234;
        sine_lut[21] =8'd237; sine_lut[22] =8'd240; sine_lut[23] =8'd243;
        sine_lut[24] =8'd245; sine_lut[25] =8'd247; sine_lut[26] =8'd249;
        sine_lut[27] =8'd251; sine_lut[28] =8'd252; sine_lut[29] =8'd253;
        sine_lut[30] =8'd254; sine_lut[31] =8'd254; sine_lut[32] =8'd255;
        sine_lut[33] =8'd254; sine_lut[34] =8'd254; sine_lut[35] =8'd253;
        sine_lut[36] =8'd252; sine_lut[37] =8'd251; sine_lut[38] =8'd249;
        sine_lut[39] =8'd247; sine_lut[40] =8'd245; sine_lut[41] =8'd243;
        sine_lut[42] =8'd240; sine_lut[43] =8'd237; sine_lut[44] =8'd234;
        sine_lut[45] =8'd230; sine_lut[46] =8'd226; sine_lut[47] =8'd222;
        sine_lut[48] =8'd218; sine_lut[49] =8'd213; sine_lut[50] =8'd208;
        sine_lut[51] =8'd203; sine_lut[52] =8'd198; sine_lut[53] =8'd193;
        sine_lut[54] =8'd188; sine_lut[55] =8'd182; sine_lut[56] =8'd176;
        sine_lut[57] =8'd170; sine_lut[58] =8'd165; sine_lut[59] =8'd158;
        sine_lut[60] =8'd152; sine_lut[61] =8'd146; sine_lut[62] =8'd140;
        sine_lut[63] =8'd134; sine_lut[64] =8'd128; sine_lut[65] =8'd122;
        sine_lut[66] =8'd116; sine_lut[67] =8'd110; sine_lut[68] =8'd104;
        sine_lut[69] =8'd98;  sine_lut[70] =8'd91;  sine_lut[71] =8'd86;
        sine_lut[72] =8'd80;  sine_lut[73] =8'd74;  sine_lut[74] =8'd68;
        sine_lut[75] =8'd63;  sine_lut[76] =8'd58;  sine_lut[77] =8'd53;
        sine_lut[78] =8'd48;  sine_lut[79] =8'd43;  sine_lut[80] =8'd38;
        sine_lut[81] =8'd34;  sine_lut[82] =8'd30;  sine_lut[83] =8'd26;
        sine_lut[84] =8'd22;  sine_lut[85] =8'd19;  sine_lut[86] =8'd16;
        sine_lut[87] =8'd13;  sine_lut[88] =8'd11;  sine_lut[89] =8'd9;
        sine_lut[90] =8'd7;   sine_lut[91] =8'd5;   sine_lut[92] =8'd4;
        sine_lut[93] =8'd3;   sine_lut[94] =8'd2;   sine_lut[95] =8'd2;
        sine_lut[96] =8'd1;   sine_lut[97] =8'd2;   sine_lut[98] =8'd2;
        sine_lut[99] =8'd3;   sine_lut[100]=8'd4;   sine_lut[101]=8'd5;
        sine_lut[102]=8'd7;   sine_lut[103]=8'd9;   sine_lut[104]=8'd11;
        sine_lut[105]=8'd13;  sine_lut[106]=8'd16;  sine_lut[107]=8'd19;
        sine_lut[108]=8'd22;  sine_lut[109]=8'd26;  sine_lut[110]=8'd30;
        sine_lut[111]=8'd34;  sine_lut[112]=8'd38;  sine_lut[113]=8'd43;
        sine_lut[114]=8'd48;  sine_lut[115]=8'd53;  sine_lut[116]=8'd58;
        sine_lut[117]=8'd63;  sine_lut[118]=8'd68;  sine_lut[119]=8'd74;
        sine_lut[120]=8'd80;  sine_lut[121]=8'd86;  sine_lut[122]=8'd91;
        sine_lut[123]=8'd98;  sine_lut[124]=8'd104; sine_lut[125]=8'd110;
        sine_lut[126]=8'd116; sine_lut[127]=8'd122;
    end

    // ----------------------------------------------------------
    // LUT索引计数器(1kHz = 50MHz / 128 / 391 ≈ 999.6Hz)
    // ----------------------------------------------------------
    localparam SAMPLE_DIV = 10'd391;

    reg [9:0] sample_cnt;
    reg [6:0] lut_index;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sample_cnt <= 10'd0;
            lut_index  <= 7'd0;
        end
        else if (enable) begin
            if (sample_cnt >= SAMPLE_DIV - 1) begin
                sample_cnt <= 10'd0;
                lut_index  <= (lut_index == 7'd127) ? 7'd0 : lut_index + 1'b1;
            end
            else
                sample_cnt <= sample_cnt + 1'b1;
        end
        else begin
            sample_cnt <= 10'd0;
            lut_index  <= 7'd0;
        end
    end

    // ----------------------------------------------------------
    // 调制信号选择与DSB输出
    // ----------------------------------------------------------
    reg [7:0] mod_signal;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            mod_signal <= 8'd128;
        else
            mod_signal <= enable ? sine_lut[lut_index] : audio_in;
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            dsb_out <= 1'b0;
        else begin
            if      (mod_signal > 8'd128) dsb_out <= carrier_in;
            else if (mod_signal < 8'd128) dsb_out <= ~carrier_in;
            else                          dsb_out <= 1'b0;
        end
    end

endmodule