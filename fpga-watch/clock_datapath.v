`timescale 1ns / 1ps

module watch_datapath (
    input clk,
    input reset,

    input hour_tens_up,
    input hour_tens_down,

    input hour_ones_up,
    input hour_ones_down,

    input min_tens_up,
    input min_tens_down,

    input min_ones_up,
    input min_ones_down,

    output [4:0] hour,
    output [5:0] min,
    output [5:0] sec
);

    // 1Hz Tick
    wire tick_1hz;

    
wire tick_sec;
wire tick_min;
wire tick_hour;
    // 시계 값을 자리별로 저장
    reg [1:0] hour_tens_reg;  // 0~2
    reg [3:0] hour_ones_reg;  // 0~9, 20시에서는 0~3

    reg [2:0] min_tens_reg;   // 0~5
    reg [3:0] min_ones_reg;   // 0~9

    reg [5:0] sec_reg;        // 0~59

    // BCD 값을 일반 이진 값으로 변환
   
    assign hour = (hour_tens_reg * 10) + hour_ones_reg;
    assign min  = (min_tens_reg  * 10) + min_ones_reg;
    assign sec  = sec_reg;

    // 100MHz → 1Hz Tick
    tick_gen_1 U_TICK_GEN_1 (
        .clk    (clk),
        .reset  (reset),
        .o_tick (tick_1hz)
    );
    // 1초마다 발생하는 Tick
assign tick_sec = tick_1hz;

// 59초에서 다음 분으로 넘어가는 Tick
assign tick_min = tick_sec && (sec == 6'd59);

// 59분에서 다음 시간으로 넘어가는 Tick
assign tick_hour = tick_min && (min == 6'd59);
    // 시간 카운트 및 자리별 설정
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            hour_tens_reg <= 2'd0;
            hour_ones_reg <= 4'd0;

            min_tens_reg  <= 3'd0;
            min_ones_reg  <= 4'd0;

            sec_reg       <= 6'd0;
        end
        else begin

            // 시간 십의 자리 증가
            if (hour_tens_up) begin
                case (hour_tens_reg)
                    2'd0: begin
                        hour_tens_reg <= 2'd1;
                    end

                    2'd1: begin
                        hour_tens_reg <= 2'd2;

                        // 24~29시는 존재하지 않으므로 최대 23
                        if (hour_ones_reg > 4'd3)
                            hour_ones_reg <= 4'd3;
                    end

                    default: begin
                        hour_tens_reg <= 2'd0;
                    end
                endcase
            end

            // 시간 십의 자리 감소
            else if (hour_tens_down) begin
                case (hour_tens_reg)
                    2'd0: begin
                        hour_tens_reg <= 2'd2;
                        // 20~23 범위 유지
                        if (hour_ones_reg > 4'd3)
                            hour_ones_reg <= 4'd3;
                    end

                    2'd1: begin
                        hour_tens_reg <= 2'd0;
                    end

                    default: begin
                        hour_tens_reg <= 2'd1;
                    end
                endcase
            end
            // 시간 일의 자리 증가
            else if (hour_ones_up) begin
                // 시간 십의 자리가 2이면 0~3만 가능
                if (hour_tens_reg == 2'd2) begin
                    if (hour_ones_reg == 4'd3)
                        hour_ones_reg <= 4'd0;
                    else
                        hour_ones_reg <= hour_ones_reg + 1'b1;
                end
                else begin
                    if (hour_ones_reg == 4'd9)
                        hour_ones_reg <= 4'd0;
                    else
                        hour_ones_reg <= hour_ones_reg + 1'b1;
                end
            end
            // 시간 일의 자리 감소
            else if (hour_ones_down) begin
                if (hour_ones_reg == 4'd0) begin
                    if (hour_tens_reg == 2'd2)
                        hour_ones_reg <= 4'd3;
                    else
                        hour_ones_reg <= 4'd9;
                end
                else begin
                    hour_ones_reg <= hour_ones_reg - 1'b1;
                end
            end
            // 분 십의 자리 증가
            else if (min_tens_up) begin
                if (min_tens_reg == 3'd5)
                    min_tens_reg <= 3'd0;
                else
                    min_tens_reg <= min_tens_reg + 1'b1;
            end

            // 분 십의 자리 감소
            else if (min_tens_down) begin
                if (min_tens_reg == 3'd0)
                    min_tens_reg <= 3'd5;
                else
                    min_tens_reg <= min_tens_reg - 1'b1;
            end

            // 분 일의 자리 증가
            else if (min_ones_up) begin
                if (min_ones_reg == 4'd9)
                    min_ones_reg <= 4'd0;
                else
                    min_ones_reg <= min_ones_reg + 1'b1;
            end

            // 분 일의 자리 감소
            else if (min_ones_down) begin
                if (min_ones_reg == 4'd0)
                    min_ones_reg <= 4'd9;
                else
                    min_ones_reg <= min_ones_reg - 1'b1;
            end
            // 자동 시계 동작
            else if (tick_1hz) begin
                if (sec_reg == 6'd59) begin
                    sec_reg <= 6'd0;
                    // 분 일의 자리 증가
                    if (min_ones_reg == 4'd9) begin
                        min_ones_reg <= 4'd0;

                        // 분 십의 자리 증가
                        if (min_tens_reg == 3'd5) begin
                            min_tens_reg <= 3'd0;

                            // 23시 59분 → 00시 00분
                            if ((hour_tens_reg == 2'd2) &&
                                (hour_ones_reg == 4'd3)) begin

                                hour_tens_reg <= 2'd0;
                                hour_ones_reg <= 4'd0;
                            end

                            // 09시 → 10시, 19시 → 20시
                            else if (hour_ones_reg == 4'd9) begin
                                hour_ones_reg <= 4'd0;
                                hour_tens_reg <= hour_tens_reg + 1'b1;
                            end

                            // 나머지 시간 증가
                            else begin
                                hour_ones_reg <= hour_ones_reg + 1'b1;
                            end
                        end
                        else begin
                            min_tens_reg <= min_tens_reg + 1'b1;
                        end
                    end
                    else begin
                        min_ones_reg <= min_ones_reg + 1'b1;
                    end
                end
                else begin
                    sec_reg <= sec_reg + 1'b1;
                end
            end
        end
    end

endmodule

module tick_gen_1 #(
    parameter F_COUNT =50 //100_000_000
)(
    input clk,
    input reset,
    output reg o_tick
);

    reg [$clog2(F_COUNT)-1:0] counter_reg;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            counter_reg <= 0;
            o_tick      <= 1'b0;
        end
        else begin
            o_tick <= 1'b0;

            if (counter_reg == F_COUNT - 1) begin
                counter_reg <= 0;
                o_tick      <= 1'b1;
            end
            else begin
                counter_reg <= counter_reg + 1'b1;
            end
        end
    end

endmodule