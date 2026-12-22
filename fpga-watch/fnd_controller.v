`timescale 1ns / 1ps

module fnd_controller #(
    parameter MSEC_WIDTH  = 7,
    parameter SEC_WIDTH   = 6,
    parameter MIN_WIDTH   = 6,
    parameter HOUR_WIDTH  = 5,
    parameter BLINK_COUNT = 50_000_000
) (
    input clk,
    input reset,

    input [MSEC_WIDTH-1:0] msec,
    input [SEC_WIDTH-1:0]  sec,
    input [MIN_WIDTH-1:0]  min,
    input [HOUR_WIDTH-1:0] hour,

    // 0: sec:msec
    // 1: hour:min
    input display_mode,

    // 시계 설정 모드
    input edit_mode,

    // 00: 시간 십의 자리
    // 01: 시간 일의 자리
    // 10: 분 십의 자리
    // 11: 분 일의 자리
    input [1:0] edit_sel,

    output [3:0] fnd_com,
    output [7:0] fnd_data
);

    wire [3:0] w_msec_digit_1;
    wire [3:0] w_msec_digit_10;

    wire [3:0] w_sec_digit_1;
    wire [3:0] w_sec_digit_10;

    wire [3:0] w_min_digit_1;
    wire [3:0] w_min_digit_10;

    wire [3:0] w_hour_digit_1;
    wire [3:0] w_hour_digit_10;


    // 기존 표시 데이터
    wire [3:0] w_msec_sec;
    wire [3:0] w_min_hour;

    // 기존 mux_2X1 출력
    wire [3:0] w_bcd_original;

    // 깜빡임 적용 후 BCD 값
    wire [3:0] w_bcd_blink;

    wire [2:0] w_digit_sel;
    wire       w_1khz;
    wire       w_dot_onoff;

    // 깜빡임
    // 100MHz에서 50,000,000클럭 = 0.5초
    localparam BLINK_WIDTH = $clog2(BLINK_COUNT);

    reg [BLINK_WIDTH-1:0] blink_counter;
    reg                   blink_state;

    always @(posedge clk or posedge reset) begin
        if (reset) begin
            blink_counter <= 0;
            blink_state   <= 1'b1;
        end
        else if (!edit_mode) begin
            blink_counter <= 0;
            blink_state   <= 1'b1;
        end
        else begin
            if (blink_counter == BLINK_COUNT - 1) begin
                blink_counter <= 0;
                blink_state   <= ~blink_state;
            end
            else begin
                blink_counter <= blink_counter + 1'b1;
            end
        end
    end

   
    // 현재 스캔 중인 자리가 선택된 자리인지 확인
    wire selected_digit;

    assign selected_digit =
        ((w_digit_sel == 3'b000) && (edit_sel == 2'b11)) ||
        ((w_digit_sel == 3'b001) && (edit_sel == 2'b10)) ||
        ((w_digit_sel == 3'b010) && (edit_sel == 2'b01)) ||
        ((w_digit_sel == 3'b011) && (edit_sel == 2'b00));

    // 깜빡임 MUX, 선택된 자리의 BCD 값을 4'hF로 변경

    assign w_bcd_blink =
        (display_mode &&
         edit_mode &&
         selected_digit &&
         !blink_state)
        ? 4'hF
        : w_bcd_original;

    // msec 분리
    digit_splitter #(
        .BIT_WIDTH(MSEC_WIDTH)
    ) U_DIGIT_SPLITTER_MSEC (
        .ds_in    (msec),
        .digit_1  (w_msec_digit_1),
        .digit_10 (w_msec_digit_10)
    );

    // sec 분리
    digit_splitter #(
        .BIT_WIDTH(SEC_WIDTH)
    ) U_DIGIT_SPLITTER_SEC (
        .ds_in    (sec),
        .digit_1  (w_sec_digit_1),
        .digit_10 (w_sec_digit_10)
    );

    // min 분리
    digit_splitter #(
        .BIT_WIDTH(MIN_WIDTH)
    ) U_DIGIT_SPLITTER_MIN (
        .ds_in    (min),
        .digit_1  (w_min_digit_1),
        .digit_10 (w_min_digit_10)
    );

    // hour 분리
    digit_splitter #(
        .BIT_WIDTH(HOUR_WIDTH)
    ) U_DIGIT_SPLITTER_HOUR (
        .ds_in    (hour),
        .digit_1  (w_hour_digit_1),
        .digit_10 (w_hour_digit_10)
    );

    // sec:msec 표시 MUX
    mux_8x1 U_MUX_8X1_MSEC_SEC (
        .sel     (w_digit_sel),

        .in0     (w_msec_digit_1),
        .in1     (w_msec_digit_10),
        .in2     (w_sec_digit_1),
        .in3     (w_sec_digit_10),

        .in4     (4'hF),
        .in5     (4'hF),
        .in6     ({3'b111, w_dot_onoff}),
        .in7     (4'hF),

        .mux_out (w_msec_sec)
    );

    // hour:min 표시 MUX
    mux_8x1 U_MUX_8X1_MIN_HOUR (
        .sel     (w_digit_sel),

        .in0     (w_min_digit_1),
        .in1     (w_min_digit_10),
        .in2     (w_hour_digit_1),
        .in3     (w_hour_digit_10),

        .in4     (4'hF),
        .in5     (4'hF),
        .in6     ({3'b111, w_dot_onoff}),
        .in7     (4'hF),

        .mux_out (w_min_hour)
    );

    // 표시 형식 선택
    // 0: sec:msec
    // 1: hour:min
    mux_2X1 U_MUX_2X1 (
        .sel     (display_mode),
        .in0     (w_msec_sec),
        .in1     (w_min_hour),
        .mux_out (w_bcd_original)
    );

    // BCD → 7-Segment
    // 기존 w_bcd_original이 아니라
    // 깜빡임이 적용된 w_bcd_blink를 입력
    bcd U_BCD (
        .bcd_in  (w_bcd_blink),
        .bcd_out (fnd_data)
    );

    // 소수점 제어
    comparator_dot #(
        .MSEC_WIDTH(MSEC_WIDTH)
    ) U_COMP_DOT (
        .msec      (msec),
        .dot_onoff (w_dot_onoff)
    );

    // FND 공통 단자 선택

    decoder_2X4 U_DEC (
        .digit_sel (w_digit_sel[1:0]),
        .fnd_com   (fnd_com)
    );

    // FND 스캔 클럭
    clk_div U_CLK_DIV (
        .clk     (clk),
        .reset   (reset),
        .o_1khz  (w_1khz)
    );

    // 0~7 스캔 카운터
    counter_8 U_COUNTER_8 (
        .clk       (w_1khz),
        .reset     (reset),
        .digit_sel (w_digit_sel)
    );

endmodule

module comparator_dot #(
    parameter MSEC_WIDTH = 7
)(
    input [MSEC_WIDTH-1:0] msec,
    output dot_onoff
);

    assign dot_onoff = (msec < 50);

endmodule


module clk_div (
    input  clk,
    input  reset,
    output o_1khz
);

    reg [15:0] counter_reg;
    reg clk_reg;

    assign o_1khz = clk_reg;

    // sequantial logic
    always @(posedge clk, posedge reset) begin
        if (reset) begin
            counter_reg <= 0;
            clk_reg <= 1'b0;
        end else begin
            counter_reg <= counter_reg + 1;
            if (counter_reg == (50000 - 1)) begin
                counter_reg <= 0;
                clk_reg <= ~clk_reg;
            end
        end
    end


endmodule

module counter_8 (
    input        clk,
    input        reset,
    output [2:0] digit_sel
);

    reg [2:0] counter_reg;

    assign digit_sel = counter_reg;

    //sequantial logic : SL
    always @(posedge clk, posedge reset) begin
        if (reset) begin
            counter_reg <= 0;

        end else begin
            //operation
            counter_reg <= counter_reg + 1; //whenever upperedge counter, 그리고 시퀀셜로직은 nonblocking
        end
    end

endmodule



module decoder_2X4 (
    input [1:0] digit_sel,
    output reg [3:0] fnd_com
);

    always @(digit_sel) begin
        case (digit_sel)
            2'b00:   fnd_com = 4'b1110;  //digit 1
            2'b01:   fnd_com = 4'b1101;  //digit 10
            2'b10:   fnd_com = 4'b1011;  //digit 100
            2'b11:   fnd_com = 4'b0111;  //digit 1000
            default: fnd_com = 4'b1111;  //default value
        endcase

    end
endmodule

module digit_splitter #(
    parameter BIT_WIDTH = 7
) (
    input  [(BIT_WIDTH-1):0] ds_in,
    output [            3:0] digit_1,
    output [            3:0] digit_10
);

    assign digit_1  = ds_in % 10;
    assign digit_10 = (ds_in / 10) % 10;

endmodule


module bcd (
    input [3:0] bcd_in,
    output reg [7:0] bcd_out
);


    always @(bcd_in) begin
        case (bcd_in)
            4'b0000: bcd_out = 8'hc0;  // 0
            4'b0001: bcd_out = 8'hf9;
            4'b0010: bcd_out = 8'ha4;
            4'b0011: bcd_out = 8'hb0;
            4'b0100: bcd_out = 8'h99;
            4'b0101: bcd_out = 8'h92;
            4'b0110: bcd_out = 8'h82;
            4'b0111: bcd_out = 8'hf8;
            4'b1000: bcd_out = 8'h80;
            4'b1001: bcd_out = 8'h90;
            4'b1010: bcd_out = 8'h88; //a
            4'b1011: bcd_out = 8'h83; //b
            4'b1100: bcd_out = 8'hc6; //c
            4'b1101: bcd_out = 8'ha1; //d
            4'b1110: bcd_out = 8'h7f; //e  dot display on
            4'b1111: bcd_out = 8'hff; //f  dot display off
            default: bcd_out = 8'hff;

        endcase

    end

endmodule



module mux_2X1 (
    input        sel,
    input  [3:0] in0,
    input  [3:0] in1,
    output [3:0] mux_out
);

   assign mux_out = (sel) ? in1 : in0;

endmodule

module mux_8x1 (
    input [2:0] sel,  //mux selection
    input [3:0] in0,  //sel 3'b000
    input [3:0] in1,  //sel 3'b001
    input [3:0] in2,  //sel 3'b010
    input [3:0] in3,  //sel 3'b011
    input [3:0] in4,  //sel 3'b100
    input [3:0] in5,  //sel 3'b101
    input [3:0] in6,  //sel 3'b110
    input [3:0] in7,  //sel 3'b111
    output reg [3:0] mux_out
);

    always @(*) begin
        case (sel)
            3'b000: mux_out = in0;
            3'b001: mux_out = in1;
            3'b010: mux_out = in2;
            3'b011: mux_out = in3;
            3'b100: mux_out = in4;
            3'b101: mux_out = in5;
            3'b110: mux_out = in6;
            3'b111: mux_out = in7;
        endcase
    end

endmodule