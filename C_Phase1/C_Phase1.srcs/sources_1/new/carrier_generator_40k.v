// ============================================================
// 文件名: carrier_generator_40k.v
// 功能描述: 生成40kHz载波，支持相位和占空比控制
//
// 修改说明：
//   1. 将 % PERIOD 取模改为减法实现（FPGA综合安全）
//   2. 增加位宽保护防止乘法溢出
//   3. effective_count改为寄存器型，消除组合逻辑毛刺
// ============================================================

module carrier_generator_40k (
    input  wire       clk,           // 50MHz系统时钟
    input  wire       rst_n,
    input  wire       enable,
    input  wire [4:0] phase_ctrl,    // 相位控制（0-31，每步11.25°）
    input  wire [7:0] duty_ctrl,     // 占空比控制（0-255对应0-100%）
    output reg        carrier_out
);

    // 40kHz周期 = 50MHz / 40kHz = 1250个时钟周期
    localparam PERIOD = 11'd1250;

    reg [10:0] counter;              // 主计数器（0~1249）
    reg [10:0] phase_offset;         // 相位偏移量（时钟数）
    reg [10:0] duty_threshold;       // 占空比阈值（时钟数）
    reg [10:0] effective_count;      // 加相偏后的等效计数值（寄存器型）

    // ============================================================
    // 相位偏移计算
    // phase_offset = phase_ctrl * 1250 / 32
    // 位宽：5位 * 11位 = 16位乘积，右移5位得11位结果
    // ============================================================
    wire [15:0] phase_mult = {11'b0, phase_ctrl} * PERIOD;  // 16位乘积

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            phase_offset <= 11'd0;
        else
            phase_offset <= phase_mult[15:5];  // 右移5位（除以32）
    end

    // ============================================================
    // 占空比阈值计算
    // duty_threshold = duty_ctrl * 1250 / 256
    // 位宽：8位 * 11位 = 19位乘积，右移8位得11位结果
    // ============================================================
    wire [18:0] duty_mult = {11'b0, duty_ctrl} * PERIOD;   // 19位乘积

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            duty_threshold <= 11'd625;  // 默认50%占空比
        else
            duty_threshold <= duty_mult[18:8];  // 右移8位（除以256）
    end

    // ============================================================
    // 主计数器
    // ============================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            counter <= 11'd0;
        end
        else if (enable) begin
            if (counter >= PERIOD - 1)
                counter <= 11'd0;
            else
                counter <= counter + 1'b1;
        end
        else begin
            counter <= 11'd0;
        end
    end

    // ============================================================
    // 等效计数值计算（用减法代替取模，避免综合问题）
    // effective_count = (counter + phase_offset) mod PERIOD
    // ============================================================
    wire [11:0] count_sum = {1'b0, counter} + {1'b0, phase_offset};

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            effective_count <= 11'd0;
        end
        else begin
            if (count_sum >= {1'b0, PERIOD})
                effective_count <= count_sum[10:0] - PERIOD;
            else
                effective_count <= count_sum[10:0];
        end
    end

    // ============================================================
    // 载波输出（基于等效计数值和占空比阈值）
    // ============================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            carrier_out <= 1'b0;
        end
        else if (enable) begin
            carrier_out <= (effective_count < duty_threshold) ? 1'b1 : 1'b0;
        end
        else begin
            carrier_out <= 1'b0;
        end
    end

endmodule