`timescale 1ns / 1ps

module btn_debounce (
    input  clk,
    input  reset,
    input  i_btn,
    output o_btn
);

    // 8비트 Shift Register
    reg [7:0] q_reg;
    // 디바운싱이 완료된 버튼 상태
    wire debounce;
    // 이전 버튼 상태 저장
    reg edge_reg;
    // 100MHz → 1kHz 샘플 신호
    parameter SAMPLE_COUNT = 100_000;

    reg [$clog2(SAMPLE_COUNT)-1:0] counter_reg;
    reg sample_tick;

    // 1kHz Sample Tick 생성
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            counter_reg <= 0;
            sample_tick <= 1'b0;
        end
        else begin
            sample_tick <= 1'b0;

            if (counter_reg == SAMPLE_COUNT - 1) begin
                counter_reg <= 0;
                sample_tick <= 1'b1;
            end
            else begin
                counter_reg <= counter_reg + 1'b1;
            end
        end
    end

    // 버튼 상태를 1kHz 주기로 8번 저장
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            q_reg <= 8'h00;
        end
        else if (sample_tick) begin
            q_reg <= {i_btn, q_reg[7:1]};
        end
    end

    // 8번 연속으로 1이 입력되면 버튼 눌림 인정
    assign debounce = &q_reg;
    // 이전 버튼 상태 저장
    always @(posedge clk or posedge reset) begin
        if (reset) begin
            edge_reg <= 1'b0;
        end
        else begin
            edge_reg <= debounce;
        end
    end
    // 상승 엣지 검출
    // 버튼을 누를 때 한 클럭 동안만 1 출력
    assign o_btn = debounce & ~edge_reg;

endmodule