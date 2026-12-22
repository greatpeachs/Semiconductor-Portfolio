`timescale 1ns / 1ps

module watch_top (
    input clk,
    input reset,
    // 1: 시계 설정 모드
    // 0: 일반 시계 모드
    input edit_mode,
    input ch_left,
    input ch_right,
    input ct_u,
    input ct_d,
    output [4:0] hour,
    output [5:0] min,
    output [5:0] sec,
    // 00: 시간 십의 자리
    // 01: 시간 일의 자리
    // 10: 분 십의 자리
    // 11: 분 일의 자리
    output [1:0] edit_sel
);


    // Controller → Datapath 연결 신호
    wire hour_tens_up;
    wire hour_tens_down;
    wire hour_ones_up;
    wire hour_ones_down;
    wire min_tens_up;
    wire min_tens_down;
    wire min_ones_up;
    wire min_ones_down;
    // Watch Controller
    watch_controller U_WATCH_CONTROLLER (
        .clk             (clk),
        .reset           (reset),
        .edit_mode       (edit_mode),
        .ch_left         (ch_left),
        .ch_right        (ch_right),
        .ct_u            (ct_u),
        .ct_d            (ct_d),
        .edit_sel        (edit_sel),
        .hour_tens_up    (hour_tens_up),
        .hour_tens_down  (hour_tens_down),
        .hour_ones_up    (hour_ones_up),
        .hour_ones_down  (hour_ones_down),
        .min_tens_up     (min_tens_up),
        .min_tens_down   (min_tens_down),
        .min_ones_up     (min_ones_up),
        .min_ones_down   (min_ones_down)
    );
    // Watch Datapath
    watch_datapath U_WATCH_DATAPATH (
        .clk             (clk),
        .reset           (reset),
        .hour_tens_up    (hour_tens_up),
        .hour_tens_down  (hour_tens_down),
        .hour_ones_up    (hour_ones_up),
        .hour_ones_down  (hour_ones_down),
        .min_tens_up     (min_tens_up),
        .min_tens_down   (min_tens_down),
        .min_ones_up     (min_ones_up),
        .min_ones_down   (min_ones_down),
        .hour            (hour),
        .min             (min),
        .sec             (sec)
    );

endmodule