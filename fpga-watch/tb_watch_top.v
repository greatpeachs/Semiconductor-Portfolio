`timescale 1ns / 1ps

module tb_watch_top();

    reg clk;
    reg reset;
    reg edit_mode;

    reg ch_left;
    reg ch_right;
    reg ct_u;
    reg ct_d;

    wire [4:0] hour;
    wire [5:0] min;
    wire [5:0] sec;
    wire [1:0] edit_sel;


    watch_top dut (
        .clk       (clk),
        .reset     (reset),
        .edit_mode (edit_mode),

        .ch_left   (ch_left),
        .ch_right  (ch_right),
        .ct_u      (ct_u),
        .ct_d      (ct_d),

        .hour      (hour),
        .min       (min),
        .sec       (sec),
        .edit_sel  (edit_sel)
    );

    // 시뮬레이션 시간 단축 실제 F_COUNT는 100_000_00
    // 100MHz Clock
    always #5 clk = ~clk;


    initial begin

        clk       = 0;
        reset     = 1;
        edit_mode = 0;

        ch_left   = 0;
        ch_right  = 0;
        ct_u      = 0;
        ct_d      = 0;


        // Reset
        #20;
        reset = 0;

        #100;


        // 시간 변경 모드
        edit_mode = 1;

        #10;


        // 시간 십의 자리 증가
        // 00:00 → 10:00
        ct_u = 1;
        #10;
        ct_u = 0;

        #20;


        // 시간 일의 자리로 이동
        // edit_sel : 00 → 01
        ch_right = 1;
        #10;
        ch_right = 0;

        #20;


        // 시간 일의 자리 증가
        // 10:00 → 11:00
        ct_u = 1;
        #10;
        ct_u = 0;

        #20;


        // 분 십의 자리로 이동
        // edit_sel : 01 → 10
        ch_right = 1;
        #10;
        ch_right = 0;

        #20;


        // 분 십의 자리 증가
        // 11:00 → 11:10
        ct_u = 1;
        #10;
        ct_u = 0;

        #20;


        // 분 일의 자리로 이동
        // edit_sel : 10 → 11
        ch_right = 1;
        #10;
        ch_right = 0;

        #20;


        // 분 일의 자리 증가
        // 11:10 → 11:11
        ct_u = 1;
        #10;
        ct_u = 0;

        #20;


        // 분 일의 자리 감소
        // 11:11 → 11:10
        ct_d = 1;
        #10;
        ct_d = 0;

        #20;


        // LEFT 버튼으로 이전 자리 이동
        // edit_sel : 11 → 10
        ch_left = 1;
        #10;
        ch_left = 0;

        #20;


        // 일반 시계 모드
        edit_mode = 0;


        // 자동 초 증가 확인
        #2000;


        $stop;

    end

endmodule