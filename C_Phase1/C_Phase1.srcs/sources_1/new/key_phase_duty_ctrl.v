// ============================================================
// 文件: key_phase_duty_ctrl.v
// 功能: 两个按键控制相位和占空比
//
// key_phase: 每次按键释放，相位 +1 (0~31循环)
// key_duty : 每次按键释放，占空比 +16 (0~255循环)
//
// 按键默认低电平按下
// ============================================================

module key_phase_duty_ctrl (
    input  wire       clk,         // 50MHz
    input  wire       rst_n,
    input  wire       key_phase,   // 低电平有效
    input  wire       key_duty,    // 低电平有效
    output reg [4:0]  phase_ctrl,  // 0~31
    output reg [7:0]  duty_ctrl    // 0~255
);

    localparam DEBOUNCE_TIME = 20'd1_000_000; // 20ms @50MHz

    // =========================================================
    // phase按键同步 + 消抖
    // =========================================================
    reg key_phase_sync0, key_phase_sync1;
    reg key_phase_stable, key_phase_prev;
    reg [19:0] key_phase_cnt;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            key_phase_sync0 <= 1'b1;
            key_phase_sync1 <= 1'b1;
        end else begin
            key_phase_sync0 <= key_phase;
            key_phase_sync1 <= key_phase_sync0;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            key_phase_cnt    <= 20'd0;
            key_phase_stable <= 1'b1;
        end else begin
            if (key_phase_sync1 != key_phase_stable) begin
                if (key_phase_cnt >= DEBOUNCE_TIME - 1) begin
                    key_phase_cnt    <= 20'd0;
                    key_phase_stable <= key_phase_sync1;
                end else begin
                    key_phase_cnt <= key_phase_cnt + 1'b1;
                end
            end else begin
                key_phase_cnt <= 20'd0;
            end
        end
    end

    // =========================================================
    // duty按键同步 + 消抖
    // =========================================================
    reg key_duty_sync0, key_duty_sync1;
    reg key_duty_stable, key_duty_prev;
    reg [19:0] key_duty_cnt;

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            key_duty_sync0 <= 1'b1;
            key_duty_sync1 <= 1'b1;
        end else begin
            key_duty_sync0 <= key_duty;
            key_duty_sync1 <= key_duty_sync0;
        end
    end

    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            key_duty_cnt    <= 20'd0;
            key_duty_stable <= 1'b1;
        end else begin
            if (key_duty_sync1 != key_duty_stable) begin
                if (key_duty_cnt >= DEBOUNCE_TIME - 1) begin
                    key_duty_cnt    <= 20'd0;
                    key_duty_stable <= key_duty_sync1;
                end else begin
                    key_duty_cnt <= key_duty_cnt + 1'b1;
                end
            end else begin
                key_duty_cnt <= 20'd0;
            end
        end
    end

    // =========================================================
    // 参数更新：按键释放时更新
    // =========================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            key_phase_prev <= 1'b1;
            key_duty_prev  <= 1'b1;
            phase_ctrl     <= 5'd0;      // 默认0相位
            duty_ctrl      <= 8'd128;    // 默认50%占空比
        end else begin
            key_phase_prev <= key_phase_stable;
            key_duty_prev  <= key_duty_stable;

            // phase键：检测稳定释放沿 0->1
            if ((key_phase_prev == 1'b0) && (key_phase_stable == 1'b1))
                phase_ctrl <= phase_ctrl + 1'b1;

            // duty键：检测稳定释放沿 0->1
            if ((key_duty_prev == 1'b0) && (key_duty_stable == 1'b1))
                duty_ctrl <= duty_ctrl + 8'd16;   // 每次加16，更容易观察
        end
    end

endmodule