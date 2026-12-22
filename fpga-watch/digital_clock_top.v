`timescale 1ns / 1ps

module digital_clock_top (
    input clk,
    input reset,
    // sw[2]  0:시간 변경모드 1:시계 모드
    // sw[1]  0: 스톱워치, 1: 시계
    // sw[0]  스톱워치 모드에서 hour:min <-> sec:msec 전환
    input [2:0] sw,
    input btn_L,
    input btn_R,
    input btn_U,
    input btn_D,
    output [3:0] fnd_com,
    output [7:0] fnd_data,
    output       led_clock_mode   // sw[1]=1(시계 모드)일 때 켜짐
);
    wire watch_mode;
    wire watch_edit_mode;

    assign watch_mode      = sw[1];
    assign watch_edit_mode = sw[1] & ~sw[2];
    // Debounce 출력
   
    wire w_btn_L;
    wire w_btn_R;
    wire w_btn_U;
    wire w_btn_D;

    // 버튼 디바운스
    // 최상위 모듈에서 총 4개만 사용
    btn_debounce U_BTN_DEBOUNCE_L (
        .clk   (clk),
        .reset (reset),
        .i_btn (btn_L),
        .o_btn (w_btn_L)
    );
    btn_debounce U_BTN_DEBOUNCE_R (
        .clk   (clk),
        .reset (reset),
        .i_btn (btn_R),
        .o_btn (w_btn_R)
    );
    btn_debounce U_BTN_DEBOUNCE_U (
        .clk   (clk),
        .reset (reset),
        .i_btn (btn_U),
        .o_btn (w_btn_U)
    );
    btn_debounce U_BTN_DEBOUNCE_D (
        .clk   (clk),
        .reset (reset),
        .i_btn (btn_D),
        .o_btn (w_btn_D)
    );

    // sw1 = 1 : 시계 컨트롤러에 전달
    // sw1 = 0 : 스톱워치 컨트롤러에 전달
    // clk는 차단하지 않으므로 두 데이터패스는 계속 동작
    // 시계용 버튼
    wire watch_btn_L;
    wire watch_btn_R;
    wire watch_btn_U;
    wire watch_btn_D;

    assign watch_btn_L = watch_edit_mode ? w_btn_L : 1'b0;
    assign watch_btn_R = watch_edit_mode ? w_btn_R : 1'b0;
    assign watch_btn_U = watch_edit_mode ? w_btn_U : 1'b0;
    assign watch_btn_D = watch_edit_mode ? w_btn_D : 1'b0;

  
    // 스톱워치용 버튼
  
    wire stopwatch_btn_L;
    wire stopwatch_btn_R;
    wire stopwatch_btn_U;
    wire stopwatch_btn_D;

    assign stopwatch_btn_L = sw[1] ? 1'b0 : w_btn_L;
    assign stopwatch_btn_R = sw[1] ? 1'b0 : w_btn_R;
    assign stopwatch_btn_U = sw[1] ? 1'b0 : w_btn_U;
    assign stopwatch_btn_D = sw[1] ? 1'b0 : w_btn_D;
    
    // 시계 출력
  
    wire [4:0] watch_hour;
    wire [5:0] watch_min;
    wire [5:0] watch_sec;

    wire [1:0] watch_edit_sel;

  
    // 시계 블록
  
    watch_top U_WATCH_TOP (
        .clk       (clk),
        .reset     (reset),
        .edit_mode (watch_edit_mode),
        .ch_left   (watch_btn_L),
        .ch_right  (watch_btn_R),
        .ct_u      (watch_btn_U),
        .ct_d      (watch_btn_D),

        .hour      (watch_hour),
        .min       (watch_min),
        .sec       (watch_sec),

        .edit_sel (watch_edit_sel)
    );

   
    // 스톱워치 출력
    wire [6:0] stopwatch_msec;
    wire [5:0] stopwatch_sec;
    wire [5:0] stopwatch_min;
    wire [4:0] stopwatch_hour;
  
    // 스톱워치 블록
    top_stopwatch U_STOPWATCH_TOP (
        .clk   (clk),
        .reset (reset),
        .btn_L (stopwatch_btn_L),
        .btn_R (stopwatch_btn_R),
        .btn_U (stopwatch_btn_U),
        .btn_D (stopwatch_btn_D),
        .msec  (stopwatch_msec),
        .sec   (stopwatch_sec),
        .min   (stopwatch_min),
        .hour  (stopwatch_hour)
    );
 
    // 출력 MUX
    // 두 블록의 동작은 모두 유지하고
    // FND에 전달할 데이터만 선택
    wire [6:0] display_msec;
    wire [5:0] display_sec;
    wire [5:0] display_min;
    wire [4:0] display_hour;

    // sw[1] = 1 : 시계 데이터 선택
    // sw[1] = 0 : 스톱워치 데이터 선택
    assign display_msec = sw[1] ? 7'd0          : stopwatch_msec;
    assign display_sec  = sw[1] ? watch_sec     : stopwatch_sec;
    assign display_min  = sw[1] ? watch_min     : stopwatch_min;
    assign display_hour = sw[1] ? watch_hour    : stopwatch_hour;
 
    // 공용 FND Controller
    // sw[1] = 1(시계) : hour:min 고정 표시
    // sw[1] = 0(스톱워치) : sw[0]으로 hour:min <-> sec:msec 전환
    wire display_format;
    assign display_format = sw[1] ? 1'b1 : sw[0];
    fnd_controller U_FND_CONTROLLER (
        .clk          (clk),
        .reset        (reset),
        .msec         (display_msec),
        .sec          (display_sec),
        .min          (display_min),
        .hour         (display_hour),   
        .display_mode (display_format),
        // 시계 설정 모드에서만 깜빡임
        .edit_mode    (watch_edit_mode),
        .edit_sel     (watch_edit_sel),        
        .fnd_com      (fnd_com),
        .fnd_data     (fnd_data)
    );
    // sw[1]=1(시계 모드)일 때 LED 점등
    assign led_clock_mode = sw[1];
endmodule