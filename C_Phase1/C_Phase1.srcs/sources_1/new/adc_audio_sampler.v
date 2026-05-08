// ============================================================
// 文件名: adc_audio_sampler.v
// 功能描述: XCS7478 8位ADC串行采样驱动
//
// XCS7478时序说明（来自数据手册）：
//   - CS低电平启动转换
//   - 提供12个SCLK时钟
//   - SDATA输出：4个前导零 + 8位转换数据（MSB first）
//   - 数据在SCLK上升沿有效，下降沿后可采样
//   - 第12个SCLK下降沿后SDATA进入三态
//   - CS拉高后等待>=1μs再开始下次转换
//
// 时序图：
//   CS    ???\_________________________________/????
//   SCLK      ?\_/?\_/?\_/?\_/?\_/...(12个)..\_/?
//   SDATA     |0000|D7|D6|D5|D4|D3|D2|D1|D0|Hi-Z
//              ^前导零^ ^------8位数据------^
// ============================================================

module adc_audio_sampler (
    input  wire       clk,           // 50MHz系统时钟
    input  wire       rst_n,         // 低电平复位

    // 采样控制
    input  wire       sample_pulse,  // 采样触发脉冲（外部定时器提供，如8kHz）

    // XCS7478硬件接口
    output reg        adc_cs_n,      // 片选，低有效（对应规格书CS引脚）
    output reg        adc_sclk,      // 串行时钟（对应规格书SCLK引脚）
    input  wire       adc_sdata,     // 串行数据输入（对应规格书SDATA引脚）

    // 采样结果输出
    output reg [7:0]  audio_data,    // 8位采样结果
    output reg        audio_valid    // 数据有效脉冲（单周期）
);

    // ============================================================
    // 状态机定义
    // ============================================================
    localparam IDLE       = 3'd0;   // 空闲，等待触发
    localparam CS_ASSERT  = 3'd1;   // 拉低CS，等待ADC唤醒（至少等到第3个SCLK下降沿）
    localparam SHIFT_DATA = 3'd2;   // 发送12个SCLK，接收数据
    localparam CS_DEASSERT= 3'd3;   // 拉高CS
    localparam CS_WAIT    = 3'd4;   // 等待>=1μs后才能开始下次转换

    reg [2:0]  state;

    // ============================================================
    // SCLK分频参数
    // 目标SCLK频率：1MHz（50MHz/50=1MHz，满足800KSPS最大采样率要求）
    // SCLK半周期 = 25个系统时钟 = 0.5μs
    // ============================================================
    localparam SCLK_HALF_DIV = 5'd25;   // 半周期计数值

    reg [4:0]  sclk_cnt;            // SCLK分频计数器
    reg        sclk_en;             // SCLK使能

    // ============================================================
    // SCLK边沿检测
    // ============================================================
    reg        sclk_r;
    wire       sclk_rising  = (~sclk_r) & adc_sclk;
    wire       sclk_falling = sclk_r & (~adc_sclk);

    // ============================================================
    // SCLK生成
    // 仅在SHIFT_DATA状态运行SCLK
    // ============================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            sclk_cnt <= 5'd0;
            adc_sclk <= 1'b0;
        end
        else if (sclk_en) begin
            if (sclk_cnt >= SCLK_HALF_DIV - 1) begin
                sclk_cnt <= 5'd0;
                adc_sclk <= ~adc_sclk;      // 翻转产生SCLK
            end
            else begin
                sclk_cnt <= sclk_cnt + 1'b1;
            end
        end
        else begin
            sclk_cnt <= 5'd0;
            adc_sclk <= 1'b0;               // 非传输状态SCLK保持低
        end
    end

    // SCLK边沿延迟寄存
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            sclk_r <= 1'b0;
        else
            sclk_r <= adc_sclk;
    end

    // ============================================================
    // 数据移位寄存器（12位：4前导零 + 8数据位）
    // 在SCLK上升沿后的下降沿采样（数据在上升沿稳定输出）
    // ============================================================
    reg [11:0] shift_reg;   // 12位移位寄存器

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            shift_reg <= 12'd0;
        end
        else begin
            // 在SCLK下降沿采样（此时SDATA已稳定）
            // 根据XCS7478时序：SDATA在SCLK上升沿后输出并保持
            if (sclk_falling && (state == SHIFT_DATA)) begin
                shift_reg <= {shift_reg[10:0], adc_sdata};
            end
        end
    end

    // ============================================================
    // SCLK计数器（计数12个完整SCLK周期）
    // 使用下降沿计数：每个下降沿代表一个完整SCLK周期结束
    // ============================================================
    reg [3:0]  bit_cnt;     // 0-12，计数SCLK下降沿次数

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            bit_cnt <= 4'd0;
        end
        else begin
            if (state == IDLE || state == CS_ASSERT) begin
                bit_cnt <= 4'd0;
            end
            else if (sclk_falling && (state == SHIFT_DATA)) begin
                bit_cnt <= bit_cnt + 1'b1;
            end
        end
    end

    // ============================================================
    // CS_WAIT延时计数器
    // 需要等待 >= 1μs，以50MHz时钟计需要 >= 50个时钟周期
    // 保守取100个时钟 = 2μs
    // ============================================================
    localparam CS_WAIT_CNT = 7'd100;

    reg [6:0]  wait_cnt;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            wait_cnt <= 7'd0;
        end
        else begin
            if (state == CS_WAIT) begin
                wait_cnt <= wait_cnt + 1'b1;
            end
            else begin
                wait_cnt <= 7'd0;
            end
        end
    end

    // ============================================================
    // CS_ASSERT等待计数器
    // CS拉低后需要等待SCLK提供，设置2个时钟的建立时间
    // ============================================================
    reg [1:0]  cs_setup_cnt;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            cs_setup_cnt <= 2'd0;
        end
        else begin
            if (state == CS_ASSERT) begin
                cs_setup_cnt <= cs_setup_cnt + 1'b1;
            end
            else begin
                cs_setup_cnt <= 2'd0;
            end
        end
    end

    // ============================================================
    // SCLK使能控制
    // ============================================================
    always @(*) begin
        sclk_en = (state == SHIFT_DATA);
    end

    // ============================================================
    // 主状态机
    // ============================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state       <= IDLE;
            adc_cs_n    <= 1'b1;        // CS初始高电平（不使能）
            audio_data  <= 8'd128;      // 初始值为中点（无符号128对应有符号0）
            audio_valid <= 1'b0;
        end
        else begin
            // 默认清除audio_valid
            audio_valid <= 1'b0;

            case (state)
                // --------------------------------------------------
                // IDLE: 等待采样触发脉冲
                // --------------------------------------------------
                IDLE: begin
                    adc_cs_n <= 1'b1;
                    if (sample_pulse) begin
                        adc_cs_n <= 1'b0;   // 拉低CS，启动转换
                        state    <= CS_ASSERT;
                    end
                end

                // --------------------------------------------------
                // CS_ASSERT: CS已拉低，等待建立时间后开始SCLK
                // 根据手册：需要等到第3个SCLK下降沿所有功能块才完全启动
                // 这里等待2个系统时钟作为CS建立时间，然后SCLK自然等待
                // --------------------------------------------------
                CS_ASSERT: begin
                    if (cs_setup_cnt >= 2'd3) begin
                        state <= SHIFT_DATA;
                    end
                end

                // --------------------------------------------------
                // SHIFT_DATA: 产生12个SCLK，接收4前导零+8位数据
                // 在第12个SCLK下降沿后（bit_cnt达到12），数据接收完成
                // --------------------------------------------------
                SHIFT_DATA: begin
                    if (sclk_falling && (bit_cnt == 4'd11)) begin
                        // 第12个下降沿：所有12位数据已移入shift_reg
                        // 此时shift_reg[11:8]=4'b0000（前导零）
                        //      shift_reg[7:0] = 8位转换结果
                        state      <= CS_DEASSERT;
                        // 注意：bit_cnt在此拍递增到12，但数据已在移位时采入
                        // shift_reg[7:0]在下一拍才稳定，所以在CS_DEASSERT中锁存
                    end
                end

                // --------------------------------------------------
                // CS_DEASSERT: 拉高CS，同时锁存数据输出
                // --------------------------------------------------
                CS_DEASSERT: begin
                    adc_cs_n    <= 1'b1;
                    // 锁存移位寄存器中的8位有效数据
                    audio_data  <= shift_reg[7:0];
                    audio_valid <= 1'b1;
                    state       <= CS_WAIT;
                end

                // --------------------------------------------------
                // CS_WAIT: 等待>=1μs（100个时钟=2μs）后允许下次转换
                // --------------------------------------------------
                CS_WAIT: begin
                    if (wait_cnt >= CS_WAIT_CNT - 1) begin
                        state <= IDLE;
                    end
                end

                default: begin
                    state    <= IDLE;
                    adc_cs_n <= 1'b1;
                end
            endcase
        end
    end

endmodule