module adc_audio_sampler (
    input  wire       clk,           // 50MHz system clock
    input  wire       rst_n,         // active low reset

    // sample trigger
    input  wire       sample_pulse,  // one pulse per sample request

    // XCS7478 interface
    output reg        adc_cs_n,      // active low CS
    output reg        adc_sclk,      // serial clock
    input  wire       adc_sdata,     // serial data out from ADC

    // sampled output
    output reg [7:0]  audio_data,
    output reg        audio_valid
);

    // =========================================================
    // XCS7478 timing requirements
    // - 12 SCLKs per conversion
    // - output format: 0000 D7 D6 D5 D4 D3 D2 D1 D0
    // - after 12th falling edge, SDATA goes Hi-Z
    // - CS must stay high >= 1us before next conversion
    // =========================================================

    localparam IDLE      = 2'd0;
    localparam TRANSFER  = 2'd1;
    localparam WAIT_HIGH = 2'd2;

    reg [1:0] state;

    // 50MHz / (2*25) = 1MHz SCLK
    localparam SCLK_HALF_DIV = 5'd25;
    reg [4:0] sclk_div_cnt;

    // edge detect for adc_sclk
    reg adc_sclk_d;
    wire sclk_rising;
    wire sclk_falling;

    assign sclk_rising  = (~adc_sclk_d) & adc_sclk;
    assign sclk_falling = adc_sclk_d & (~adc_sclk);

    // count 12 falling edges
    reg [3:0] bit_cnt;

    // shift all 12 bits: 0000 + D7..D0
    reg [11:0] shift_reg;

    // CS high wait: >= 1us, here use 2us margin = 100 cycles @50MHz
    localparam WAIT_CNT_MAX = 7'd100;
    reg [6:0] wait_cnt;

    // ---------------------------------------------------------
    // adc_sclk delay register
    // ---------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n)
            adc_sclk_d <= 1'b0;
        else
            adc_sclk_d <= adc_sclk;
    end

    // ---------------------------------------------------------
    // main state machine + clock generation
    // ---------------------------------------------------------
    always @(posedge clk or negedge rst_n) begin
        if (!rst_n) begin
            state        <= IDLE;
            adc_cs_n     <= 1'b1;
            adc_sclk     <= 1'b0;
            sclk_div_cnt <= 5'd0;
            bit_cnt      <= 4'd0;
            shift_reg    <= 12'd0;
            wait_cnt     <= 7'd0;
            audio_data   <= 8'd128;
            audio_valid  <= 1'b0;
        end else begin
            audio_valid <= 1'b0;  // default

            case (state)
                // =================================================
                // IDLE: wait for sample request
                // =================================================
                IDLE: begin
                    adc_cs_n     <= 1'b1;
                    adc_sclk     <= 1'b0;
                    sclk_div_cnt <= 5'd0;
                    bit_cnt      <= 4'd0;
                    wait_cnt     <= 7'd0;

                    if (sample_pulse) begin
                        adc_cs_n  <= 1'b0;     // start conversion
                        adc_sclk  <= 1'b0;
                        shift_reg <= 12'd0;
                        bit_cnt   <= 4'd0;
                        state     <= TRANSFER;
                    end
                end

                // =================================================
                // TRANSFER: generate 12 SCLKs and sample SDATA
                // sample on SCLK falling edge
                // =================================================
                TRANSFER: begin
                    if (sclk_div_cnt == SCLK_HALF_DIV - 1) begin
                        sclk_div_cnt <= 5'd0;
                        adc_sclk     <= ~adc_sclk;
                    end else begin
                        sclk_div_cnt <= sclk_div_cnt + 1'b1;
                    end

                    // sample data on falling edge
                    if (sclk_falling) begin
                        shift_reg <= {shift_reg[10:0], adc_sdata};

                        if (bit_cnt == 4'd11) begin
                            // 12th falling edge: current adc_sdata is the last bit
                            // full 12 bits = {shift_reg[10:0], adc_sdata}
                            // valid data are lower 8 bits after removing leading 4 zeros
                            audio_data  <= {shift_reg[6:0], adc_sdata};
                            audio_valid <= 1'b1;

                            adc_cs_n    <= 1'b1;   // end conversion
                            adc_sclk    <= 1'b0;
                            sclk_div_cnt<= 5'd0;
                            wait_cnt    <= 7'd0;
                            state       <= WAIT_HIGH;
                        end else begin
                            bit_cnt <= bit_cnt + 1'b1;
                        end
                    end
                end

                // =================================================
                // WAIT_HIGH: keep CS high for >=1us
                // =================================================
                WAIT_HIGH: begin
                    adc_cs_n <= 1'b1;
                    adc_sclk <= 1'b0;

                    if (wait_cnt >= WAIT_CNT_MAX - 1) begin
                        state <= IDLE;
                    end else begin
                        wait_cnt <= wait_cnt + 1'b1;
                    end
                end

                default: begin
                    state        <= IDLE;
                    adc_cs_n     <= 1'b1;
                    adc_sclk     <= 1'b0;
                    sclk_div_cnt <= 5'd0;
                    bit_cnt      <= 4'd0;
                    shift_reg    <= 12'd0;
                    wait_cnt     <= 7'd0;
                    audio_valid  <= 1'b0;
                end
            endcase
        end
    end

endmodule