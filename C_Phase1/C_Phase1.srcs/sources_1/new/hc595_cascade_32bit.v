// ============================================================
// 文件名: hc595_parallel_32bit.v
// 描述: 4片74HC595并联驱动，32位数据同步串行输出
//
// 并联架构:
//   4片595共用 SRCLK / RCLK / OE_N / SRCLR_N
//   各自独立的 SER 输入:
//     sr_ser[0] → 第1片595 SER → T1~T8   (data_in[31:24])
//     sr_ser[1] → 第2片595 SER → T9~T16  (data_in[23:16])
//     sr_ser[2] → 第3片595 SER → T17~T24 (data_in[15:8])
//     sr_ser[3] → 第4片595 SER → T25+未用(data_in[7:0])
//
// 发送顺序: MSB first (每字节bit7先发)
// SRCLK频率: 50MHz / 10 = 5MHz
// 完整传输时间: 8位 / 5MHz = 1.6us << 25us(载波周期)，满足实时性
// ============================================================

module hc595_parallel_32bit (
    input  wire        clk,
    input  wire        rst_n,

    // 74HC595接口
    output reg  [3:0]  sr_ser,      // 4路并联串行数据(各自独立)
    output reg         sr_srclk,    // 移位时钟(4片共用)
    output reg         sr_rclk,     // 锁存时钟(4片共用)
    output reg         sr_oe_n,     // 输出使能(低有效，固定为0)
    output reg         sr_srclr_n,  // 移位清零(高有效，固定为1)

    // 数据接口
    input  wire [31:0] data_in,     // 32位输入数据
    input  wire        data_valid,  // 数据有效脉冲(单周期)
    output reg         busy         // 忙标志(传输期间为1)
);

    // ----------------------------------------------------------
    // 参数定义
    // SRCLK半周期 = 5个50MHz时钟 → SRCLK = 5MHz
    // ----------------------------------------------------------
    localparam SRCLK_HALF = 4'd5;

    localparam S_IDLE  = 2'd0;  // 空闲，等待数据
    localparam S_SHIFT = 2'd1;  // 移位，发送8位数据
    localparam S_LATCH = 2'd2;  // 锁存，产生RCLK脉冲
    localparam S_DONE  = 2'd3;  // 完成，清忙返回空闲

    // ----------------------------------------------------------
    // 内部信号
    // ----------------------------------------------------------
    reg [1:0]  state;
    reg [3:0]  srclk_cnt;    // SRCLK半周期计数
    reg [2:0]  bit_cnt;      // 当前发送位索引(0~7，0对应MSB)
    reg [3:0]  latch_cnt;    // 锁存阶段计数
    reg [31:0] shift_data;   // 锁存的待发送数据
    reg        srclk_r;      // SRCLK延迟，用于边沿检测

    wire srclk_rising  =  sr_srclk & ~srclk_r;
    wire srclk_falling = ~sr_srclk &  srclk_r;

    // ----------------------------------------------------------
    // SRCLK延迟寄存器
    // ----------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) srclk_r <= 1'b0;
        else        srclk_r <= sr_srclk;
    end

    // ----------------------------------------------------------
    // SRCLK生成(仅S_SHIFT状态运行)
    // ----------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            srclk_cnt <= 4'd0;
            sr_srclk  <= 1'b0;
        end
        else if (state == S_SHIFT) begin
            if (srclk_cnt >= SRCLK_HALF - 1) begin
                srclk_cnt <= 4'd0;
                sr_srclk  <= ~sr_srclk;
            end
            else
                srclk_cnt <= srclk_cnt + 1'b1;
        end
        else begin
            srclk_cnt <= 4'd0;
            sr_srclk  <= 1'b0;
        end
    end

    // ----------------------------------------------------------
    // 主状态机
    // ----------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state      <= S_IDLE;
            sr_ser     <= 4'b0000;
            sr_rclk    <= 1'b0;
            sr_oe_n    <= 1'b0;     // 输出始终使能
            sr_srclr_n <= 1'b1;     // 不清零
            busy       <= 1'b0;
            bit_cnt    <= 3'd0;
            latch_cnt  <= 4'd0;
            shift_data <= 32'd0;
        end
        else begin
            case (state)

                // --------------------------------------------------
                // 空闲：等待有效数据
                // --------------------------------------------------
                S_IDLE: begin
                    busy    <= 1'b0;
                    sr_rclk <= 1'b0;
                    if (data_valid) begin
                        shift_data <= data_in;  // 锁存数据
                        bit_cnt    <= 3'd0;
                        busy       <= 1'b1;
                        state      <= S_SHIFT;
                    end
                end

                // --------------------------------------------------
                // 移位：SRCLK下降沿更新SER，上升沿595采样
                // 发送8位(MSB first)，bit_cnt=0对应最高位
                //
                // SER数据对应关系:
                //   sr_ser[0]: shift_data[31:24] 的第bit_cnt位(从MSB)
                //   sr_ser[1]: shift_data[23:16] 的第bit_cnt位
                //   sr_ser[2]: shift_data[15:8]  的第bit_cnt位
                //   sr_ser[3]: shift_data[7:0]   的第bit_cnt位
                // --------------------------------------------------
                S_SHIFT: begin
                    // SRCLK下降沿：准备下一位数据到SER
                    if (srclk_falling) begin
                        sr_ser[0] <= shift_data[31 - bit_cnt];
                        sr_ser[1] <= shift_data[23 - bit_cnt];
                        sr_ser[2] <= shift_data[15 - bit_cnt];
                        sr_ser[3] <= shift_data[7  - bit_cnt];
                    end
                    // SRCLK上升沿：595采样SER，更新位计数
                    if (srclk_rising) begin
                        if (bit_cnt == 3'd7) begin
                            latch_cnt <= 4'd0;
                            state     <= S_LATCH;
                        end
                        else
                            bit_cnt <= bit_cnt + 1'b1;
                    end
                end

                // --------------------------------------------------
                // 锁存：产生RCLK高脉冲(宽度约5个时钟=100ns)
                // 将移位寄存器内容传输到输出锁存器
                // --------------------------------------------------
                S_LATCH: begin
                    latch_cnt <= latch_cnt + 1'b1;
                    if (latch_cnt < 4'd5)
                        sr_rclk <= 1'b1;
                    else begin
                        sr_rclk <= 1'b0;
                        if (latch_cnt >= 4'd9)
                            state <= S_DONE;
                    end
                end

                // --------------------------------------------------
                // 完成：清忙标志，返回空闲
                // --------------------------------------------------
                S_DONE: begin
                    busy  <= 1'b0;
                    state <= S_IDLE;
                end

                default: state <= S_IDLE;
            endcase
        end
    end

endmodule