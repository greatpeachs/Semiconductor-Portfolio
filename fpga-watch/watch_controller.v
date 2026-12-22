`timescale 1ns / 1ps

module watch_controller (
    input clk,
    input reset,

    // 1: 시계 설정 모드
    // 0: 일반 시계 모드
    input edit_mode,

    input ch_left,
    input ch_right,
    input ct_u,
    input ct_d,

    output reg [1:0] edit_sel,

    output hour_tens_up,
    output hour_tens_down,

    output hour_ones_up,
    output hour_ones_down,

    output min_tens_up,
    output min_tens_down,

    output min_ones_up,
    output min_ones_down
);

    // 수정할 자리 선택
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            edit_sel <= 2'b00;
        end
        else if (!edit_mode) begin
            // 설정 모드가 아니면 처음 자리로 초기화
            edit_sel <= 2'b00;
        end
        else begin
            // 왼쪽 자리 이동
            if (ch_left) begin
                if (edit_sel == 2'b00)
                    edit_sel <= 2'b11;
                else
                    edit_sel <= edit_sel - 1'b1;
            end

            // 오른쪽 자리 이동
            else if (ch_right) begin
                if (edit_sel == 2'b11)
                    edit_sel <= 2'b00;
                else
                    edit_sel <= edit_sel + 1'b1;
            end
        end
    end

    // 선택한 자리에만 UP/DOWN 버튼 전달
    assign hour_tens_up =
        edit_mode && (edit_sel == 2'b00) && ct_u;

    assign hour_tens_down =
        edit_mode && (edit_sel == 2'b00) && ct_d;

    assign hour_ones_up =
        edit_mode && (edit_sel == 2'b01) && ct_u;

    assign hour_ones_down =
        edit_mode && (edit_sel == 2'b01) && ct_d;

    assign min_tens_up =
        edit_mode && (edit_sel == 2'b10) && ct_u;

    assign min_tens_down =
        edit_mode && (edit_sel == 2'b10) && ct_d;

    assign min_ones_up =
        edit_mode && (edit_sel == 2'b11) && ct_u;

    assign min_ones_down =
        edit_mode && (edit_sel == 2'b11) && ct_d;

endmodule