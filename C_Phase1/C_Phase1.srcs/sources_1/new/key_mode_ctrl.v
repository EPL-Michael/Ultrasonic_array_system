// ============================================================
// 文件名: key_mode_ctrl.v
// 描述: 按键消抖 + 每次释放切换工作模式(0→1→2→3→0循环)
//
// 消抖方案:
//   连续20ms检测到稳定电平才更新稳定值
//   检测按键释放沿(低→高)时切换模式，避免长按重复触发
// ============================================================

module key_mode_ctrl (
    input  wire        clk,       // 50MHz系统时钟
    input  wire        rst_n,     // 低电平异步复位
    input  wire        key_in,    // 按键输入(低电平有效)
    output reg  [1:0]  work_mode  // 工作模式输出
);

    localparam DEBOUNCE_TIME = 20'd1_000_000;  // 20ms @ 50MHz

    reg [19:0] debounce_cnt;
    reg        key_sync0, key_sync1;  // 两级同步，消除亚稳态
    reg        key_stable;            // 消抖后的稳定电平
    reg        key_prev;              // 上一拍稳定值，用于边沿检测

    // ----------------------------------------------------------
    // 两级同步寄存器
    // ----------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            key_sync0 <= 1'b1;
            key_sync1 <= 1'b1;
        end
        else begin
            key_sync0 <= key_in;
            key_sync1 <= key_sync0;
        end
    end

    // ----------------------------------------------------------
    // 消抖计数器
    // 同步值与稳定值不同时计数，满20ms则更新稳定值
    // ----------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            debounce_cnt <= 20'd0;
            key_stable   <= 1'b1;
        end
        else begin
            if (key_sync1 != key_stable) begin
                if (debounce_cnt >= DEBOUNCE_TIME - 1) begin
                    debounce_cnt <= 20'd0;
                    key_stable   <= key_sync1;
                end
                else
                    debounce_cnt <= debounce_cnt + 1'b1;
            end
            else
                debounce_cnt <= 20'd0;
        end
    end

    // ----------------------------------------------------------
    // 释放沿检测(stable: 0→1)，切换模式
    // 2位自动溢出循环: 00→01→10→11→00
    // ----------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            key_prev  <= 1'b1;
            work_mode <= 2'b00;
        end
        else begin
            key_prev <= key_stable;
            if (key_stable == 1'b1 && key_prev == 1'b0)
                work_mode <= work_mode + 1'b1;
        end
    end

endmodule