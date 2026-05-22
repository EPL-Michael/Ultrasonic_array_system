// ============================================================
// 文件名: ultrasonic_array_system.v
// 描述: 超声阵列定向音频系统顶层模块
//
// 硬件连接:
//   前3片74HC595(并联bit[31:8]): 12个UCC27624 → T1~T24
//   第4片74HC595(bit[7:0]):      1个UCC27624  → T25(仅用bit[7])
//
// 74HC595数据位映射(MSB first发送):
//   bit[31:24] → 第1片595 → UCC27624 x4 → T1~T8
//   bit[23:16] → 第2片595 → UCC27624 x4 → T9~T16
//   bit[15:8]  → 第3片595 → UCC27624 x4 → T17~T24
//   bit[7]     → 第4片595 QA → UCC27624  → T25
//   bit[6:0]   → 第4片595 QB~QH → 未接，置0
//
// 工作模式(按键切换):
//   2'b00: 任务1 - 单换能器40kHz载波，幅度相位可控
//   2'b01: 任务2 - 5×5阵列同相驱动，验证指向性
//   2'b10: 任务3 - DSB调幅(内部1kHz正弦调制)
//   2'b11: 任务4 - 实时音频采集DSB调幅
//
// 时钟: 50MHz
// ============================================================

module ultrasonic_array_system (
    // 系统时钟与复位
    input  wire        clk,          // 50MHz系统时钟
    input  wire        rst_n,        // 低电平异步复位

    // 按键输入(低电平有效)
    input  wire        key_mode,     // 模式切换按键
    
    input  wire        key_phase,    // 相位调节按键
    input  wire        key_duty,     // 占空比调节按键

    // 74HC595并联接口(4片共用控制线，4路独立数据线)
    output wire [3:0]  sr_ser,       // 4路并联串行数据输出
    output wire        sr_srclk,     // 移位时钟(4片共用)
    output wire        sr_rclk,      // 锁存时钟(4片共用)
    output wire        sr_oe_n,      // 输出使能(低有效，4片共用)
    output wire        sr_srclr_n,   // 移位清零(高有效，4片共用)

    // XCS7478 ADC接口(任务4使用)
    output wire        adc_cs_n,     // ADC片选(低有效)
    output wire        adc_sclk,     // ADC串行时钟
    input  wire        adc_sdata,    // ADC串行数据输入

    // 状态指示LED
    output wire [1:0]  mode_led      // 工作模式指示LED
);

    // ==========================================================
    // 内部参数定义
    // ==========================================================
    
    // 相位控制: 0~31，每步11.25°，此处默认0°(同相)
//    localparam PHASE_CTRL = 5'd0;    // 可修改为0~31任意值
    
    // 占空比控制: 0~255对应0~100%，此处默认50%占空比
//    localparam DUTY_CTRL  = 8'd192;  // 128对应50%，可修改为0~255

    // ==========================================================
    // 内部信号声明
    // ==========================================================

    // 工作模式
//    wire [1:0]  work_mode;
    
//    wire [4:0] phase_ctrl;
//    wire [7:0] duty_ctrl;

//    // 载波与DSB信号
//    wire        carrier_out;
//    wire        dsb_out;

//    // ADC采样数据
//    wire [7:0]  audio_data;
//    wire        audio_valid;

//    // ADC采样脉冲(8kHz)
//    localparam ADC_SAMPLE_DIV = 16'd6250;  // 50MHz / 8kHz = 6250
//    reg  [15:0] adc_sample_cnt;
//    reg         adc_sample_pulse;

//    // 阵列驱动信号(25路)
//    wire [24:0] array_output;
//    wire        update_trigger;

//    // 595驱动数据
//    reg  [31:0] hc595_data;
//    reg         hc595_valid;
//    wire        hc595_busy;

// ==========================================================
// 内部信号声明
// ==========================================================
wire [1:0]  work_mode;
wire [4:0]  phase_ctrl;
wire [7:0]  duty_ctrl;

wire        carrier_out;
wire        dsb_out;
wire        ext_audio_mod_out;

wire [7:0]  audio_data;
wire        audio_valid;

localparam ADC_SAMPLE_DIV = 16'd6250;
reg  [15:0] adc_sample_cnt;
reg         adc_sample_pulse;

wire [24:0] array_output;
wire        update_trigger;

reg  [31:0] hc595_data;
reg         hc595_valid;
wire        hc595_busy;

    // ==========================================================
    // 按键模式切换
    // ==========================================================
    key_mode_ctrl u_key_mode (
        .clk       (clk),
        .rst_n     (rst_n),
        .key_in    (key_mode),
        .work_mode (work_mode)
    );

    // ==========================================================
    // 40kHz载波发生器
    // 相位和占空比使用固定内部参数
    // ==========================================================
    carrier_generator_40k u_carrier (
        .clk         (clk),
        .rst_n       (rst_n),
        .enable      (1'b1),
        .phase_ctrl  (phase_ctrl),   // 使用内部参数
        .duty_ctrl   (duty_ctrl),    // 使用内部参数
        .carrier_out (carrier_out)
    );

    // ==========================================================
    // DSB调制器
    // enable=1: 内部1kHz正弦LUT(任务3)
    // enable=0: 外部audio_in(任务4)
    // ==========================================================
//    dsb_modulator_1k u_dsb (
//        .clk        (clk),
//        .rst_n      (rst_n),
//        .enable     (work_mode == 2'b10),
//        .carrier_in (carrier_out),
//        .audio_in   (audio_data),
//        .dsb_out    (dsb_out)
//    );

// ==========================================================
// DSB调制器：模式10内部测试用
// ==========================================================
dsb_modulator_1k u_dsb (
    .clk        (clk),
    .rst_n      (rst_n),
    .enable     (work_mode == 2'b10),
    .carrier_in (carrier_out),
    .audio_in   (audio_data),
    .dsb_out    (dsb_out)
);

    // ==========================================================
    // XCS7478 ADC采样器(任务4使用)
    // ==========================================================
//    adc_audio_sampler u_adc (
//        .clk          (clk),
//        .rst_n        (rst_n),
//        .sample_pulse (adc_sample_pulse && (work_mode == 2'b11)),
//        .adc_cs_n     (adc_cs_n),
//        .adc_sclk     (adc_sclk),
//        .adc_sdata    (adc_sdata),
//        .audio_data   (audio_data),
//        .audio_valid  (audio_valid)
//    );

// ==========================================================
// ADC采样
// ==========================================================
adc_audio_sampler u_adc (
    .clk          (clk),
    .rst_n        (rst_n),
    .sample_pulse (adc_sample_pulse && (work_mode == 2'b11)),
    .adc_cs_n     (adc_cs_n),
    .adc_sclk     (adc_sclk),
    .adc_sdata    (adc_sdata),
    .audio_data   (audio_data),
    .audio_valid  (audio_valid)
);

// ==========================================================
// 模式11：外部ADC音频PWM包络调制
// ==========================================================
//audio_pwm_modulator u_audio_pwm (
//    .clk        (clk),
//    .rst_n      (rst_n),
//    .audio_valid(audio_valid),
//    .audio_in   (audio_data),
//    .carrier_in (carrier_out),
//    .mod_out    (ext_audio_mod_out)
//);

audio_pdm_modulator u_audio_pdm (
    .clk        (clk),
    .rst_n      (rst_n),
    .audio_valid(audio_valid),
    .audio_in   (audio_data),
    .carrier_in (carrier_out),
    .mod_out    (ext_audio_mod_out)
);

    // ==========================================================
    // 阵列驱动控制(25路输出)
    // ==========================================================
//    array_driver_5x5 u_array (
//        .clk           (clk),
//        .rst_n         (rst_n),
//        .work_mode     (work_mode),
//        .carrier_in    (carrier_out),
//        .dsb_in        (dsb_out),
//        .array_output  (array_output),
//        .update_trigger(update_trigger)
//    );

// ==========================================================
// 阵列输出驱动
// ==========================================================
array_driver_5x5 u_array (
    .clk             (clk),
    .rst_n           (rst_n),
    .work_mode       (work_mode),
    .carrier_in      (carrier_out),
    .dsb_in          (dsb_out),
    .ext_audio_mod_in(ext_audio_mod_out),
    .array_output    (array_output),
    .update_trigger  (update_trigger)
);

    // ==========================================================
    // 74HC595并联驱动器
    // ==========================================================
    hc595_parallel_32bit u_hc595 (
        .clk        (clk),
        .rst_n      (rst_n),
        .sr_ser     (sr_ser),
        .sr_srclk   (sr_srclk),
        .sr_rclk    (sr_rclk),
        .sr_oe_n    (sr_oe_n),
        .sr_srclr_n (sr_srclr_n),
        .data_in    (hc595_data),
        .data_valid (hc595_valid),
        .busy       (hc595_busy)
    );

        // ==========================================================
    // 相位/占空比按键控制
    // ==========================================================
    key_phase_duty_ctrl u_key_phase_duty (
        .clk        (clk),
        .rst_n      (rst_n),
        .key_phase  (key_phase),
        .key_duty   (key_duty),
        .phase_ctrl (phase_ctrl),
        .duty_ctrl  (duty_ctrl)
    );
    
    // ==========================================================
    // 595数据拼装
    //
    // 发送顺序MSB first：bit[31]最先移入
    //   bit[31:24] → 第1片595 → T1~T8
    //   bit[23:16] → 第2片595 → T9~T16
    //   bit[15:8]  → 第3片595 → T17~T24
    //   bit[7]     → 第4片595 QA → T25
    //   bit[6:0]   → 第4片595 QB~QH → 未接，置0
    // ==========================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            hc595_data <= 32'd0;
        end
        else begin
            hc595_data[31:8] <= array_output[23:0];  // T1~T24
//            hc595_data[7:0]  <= {8{array_output[24]}};   // 临时调试用
            hc595_data[0]    <= array_output[24];     // T25
            hc595_data[7:1]  <= 7'b0000000;           // 未用位置0
        end
    end

    // ==========================================================
    // 595更新触发(update_trigger为单周期脉冲，busy时丢弃)
    // ==========================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            hc595_valid <= 1'b0;
        else
            hc595_valid <= (update_trigger && !hc595_busy) ? 1'b1 : 1'b0;
    end

    // ==========================================================
    // ADC采样率定时器(8kHz)
    // 50MHz / 8kHz = 6250个时钟周期
    // ==========================================================
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            adc_sample_cnt   <= 16'd0;
            adc_sample_pulse <= 1'b0;
        end
        else begin
            if (adc_sample_cnt >= ADC_SAMPLE_DIV - 1) begin
                adc_sample_cnt   <= 16'd0;
                adc_sample_pulse <= 1'b1;
            end
            else begin
                adc_sample_cnt   <= adc_sample_cnt + 1'b1;
                adc_sample_pulse <= 1'b0;
            end
        end
    end

    // ==========================================================
    // 状态指示
    // ==========================================================
    assign mode_led = work_mode;

endmodule