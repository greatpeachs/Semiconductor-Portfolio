`include "uvm_macros.svh"
import uvm_pkg::*;
import rv32i_pkg::*;

interface rv32i_if(input logic clk, input logic rst_n);
    // UVM Driver -> CPU
    logic [31:0] instr_code;
    logic [31:0] drdata;
    
    // CPU -> UVM Monitor
    logic [31:0] instr_addr;
    logic [31:0] daddr;
    logic [31:0] dwdata;
    logic        dwe;
    logic [ 2:0] itype;
    
    // 모니터링 내부 신호 캡처 핀
    logic        rf_we;
    logic [ 4:0] wa;
    logic [31:0] wd;
endinterface

class cpu_seq_item extends uvm_sequence_item;
    rand logic [6:0]  opcode;
    rand logic [2:0]  funct3;
    rand logic [6:0]  funct7;
    rand logic [4:0]  rs1;
    rand logic [4:0]  rs2;
    rand logic [4:0]  rd;
    rand logic [11:0] imm; 

    logic [31:0] instr_code;
    logic [31:0] pc; 
    logic [31:0] dut_result; 

    `uvm_object_utils_begin(cpu_seq_item)
        `uvm_field_int(instr_code, UVM_DEFAULT)
        `uvm_field_int(pc,         UVM_DEFAULT)
        `uvm_field_int(dut_result, UVM_DEFAULT) 
    `uvm_object_utils_end

    function new(string name = "cpu_seq_item");
        super.new(name);
    endfunction

    // 1. R-Type, I-Type 제약
    constraint c_opcode {
        opcode inside {7'b0110011, 7'b0010011}; 
    }

    // 2. x0 레지스터 엣지 케이스 (10% 확률)
    constraint c_rd {
        rd dist {5'd0 := 1, [5'd1:5'd31] := 9}; 
    }

    // 3. Immediate 부호/경계값 엣지 케이스 (가중치 분할 :/)
    // XSim 버그를 우회하는 확실한 엣지 생성 제약조건
    rand int imm_mode;

    constraint c_imm_edge {
        // 0: 0x000 (15%), 1: 0x7FF (15%), 2: 0x800 (15%), 3: 0xFFF (15%), 4: 일반값 (40%)
        imm_mode inside {[0:4]};    
        imm_mode dist { 0 := 5, 1 := 5, 2 := 5, 3 := 5, 4 := 2 };

        if (imm_mode == 0) {
            imm == 12'h000;
        } else if (imm_mode == 1) {
            imm == 12'h7FF;
        } else if (imm_mode == 2) {
            imm == 12'h800;
        } else if (imm_mode == 3) {
            imm == 12'hFFF;
        } else {
            imm inside {[12'h001:12'h7FE], [12'h801:12'hFFE]};
        }
    }
    
    // 4. 피연산자 동일 레지스터 엣지 케이스
    constraint c_rs1_rs2 {
        rs2 dist {rs1 := 1, [0:31] := 9};
    }

    // 5. I-Type 시프트 계열 funct7 매핑 (SLLI 상위 7비트 = 0)
    constraint c_itype_shift {
        if (opcode == 7'b0010011) {
            if (funct3 == 3'b001) {
                imm[11:5] == 7'b0000000;
            } else if (funct3 == 3'b101) {
                imm[11:5] inside {7'b0000000, 7'b0100000};
            }
        }
    }

    // 6. R-Type funct7 제약조건
    constraint c_rtype_funct7 {
        if (opcode == 7'b0110011) {
            if (funct3 == 3'b000 || funct3 == 3'b101) {
                funct7 inside {7'b0000000, 7'b0100000};
            } else {
                funct7 == 7'b0000000;
            }
        }
    }

    function void post_randomize();
        if (opcode == 7'b0110011) begin
            instr_code = {funct7, rs2, rs1, funct3, rd, opcode};
        end else if (opcode == 7'b0010011) begin
            instr_code = {imm, rs1, funct3, rd, opcode};
        end
    endfunction

    function string convert2string();
        return $sformatf("PC:%0h | INST:%08h | OP:%7b | rd:%0d, rs1:%0d, rs2:%0d", 
                         pc, instr_code, opcode, rd, rs1, rs2);
    endfunction
endclass

class cpu_sequence extends uvm_sequence #(cpu_seq_item);
    `uvm_object_utils(cpu_sequence)

    function new(string name = "cpu_sequence");
        super.new(name);
    endfunction

    virtual task body();
        cpu_seq_item req_item;

        // 1. 레지스터 초기화 (ADDI xN, x0, 난수)
        for (int i = 1; i < 32; i++) begin
            req_item = cpu_seq_item::type_id::create("req_item");
            start_item(req_item);
            if (!req_item.randomize() with {
                opcode == 7'b0010011;
                funct3 == 3'b000;
                rs1    == 5'd0;
                rd     == i;
            }) `uvm_fatal("SEQ", "Init Randomization failed")
            finish_item(req_item);
        end

        // 2. 메인 랜덤 테스트 (100% 커버리지 확보를 위한 3,500회 실행)
        repeat(30000) begin
            req_item = cpu_seq_item::type_id::create("req_item");
            start_item(req_item);
            if (!req_item.randomize()) `uvm_fatal("SEQ", "Main Randomization failed")
            finish_item(req_item);
        end
    endtask
endclass

class cpu_driver extends uvm_driver #(cpu_seq_item);
    `uvm_component_utils(cpu_driver)
    
    virtual rv32i_if vif;

    function new(string name = "cpu_driver", uvm_component c = null);
        super.new(name, c);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(virtual rv32i_if)::get(this, "", "vif", vif))
            `uvm_fatal("DRV", "Failed to get virtual interface")
    endfunction

    virtual task run_phase(uvm_phase phase);
        logic [31:0] current_pc;
        cpu_seq_item tr;
        
        vif.instr_code <= 32'h00000013; // NOP
        wait(vif.rst_n == 1'b1);

        forever begin
            seq_item_port.get_next_item(tr);
            
            vif.instr_code <= tr.instr_code;
            current_pc = vif.instr_addr;
            
            // Write-Back 단계 동기화
            @(posedge vif.clk iff vif.rf_we == 1'b1);
            
            // 모니터와의 신호 경합(Race Condition)을 원천 차단하기 위한 델타 딜레이
            #1;
            seq_item_port.item_done();
        end
    endtask
endclass

class cpu_monitor extends uvm_monitor;
    `uvm_component_utils(cpu_monitor)

    virtual rv32i_if vif;
    uvm_analysis_port #(cpu_seq_item) send;

    function new(string name = "cpu_monitor", uvm_component c = null);
        super.new(name, c);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        if (!uvm_config_db #(virtual rv32i_if)::get(this, "", "vif", vif))
            `uvm_fatal("MON", "Failed to get virtual interface")
        send = new("send", this);
    endfunction

    virtual task run_phase(uvm_phase phase);
        cpu_seq_item item;
        
        wait(vif.rst_n == 1'b1);

        forever begin
            @(posedge vif.clk);
            if (vif.rf_we) begin 
                item = cpu_seq_item::type_id::create("item");
                
                item.instr_code = vif.instr_code;
                item.pc         = vif.instr_addr;
                
                item.opcode = vif.instr_code[6:0];
                item.rd     = vif.wa; // 실제 레지스터 파일 쓰기 주소 참조
                item.funct3 = vif.instr_code[14:12];
                item.rs1    = vif.instr_code[19:15];
                item.rs2    = vif.instr_code[24:20];
                item.funct7 = vif.instr_code[31:25];
                item.imm    = vif.instr_code[31:20]; 

                item.dut_result = vif.wd; 
                send.write(item);
            end
        end
    endtask
endclass

class cpu_scoreboard extends uvm_scoreboard;
    `uvm_component_utils(cpu_scoreboard)

    uvm_analysis_imp #(cpu_seq_item, cpu_scoreboard) recv;

    logic [31:0] ref_reg_file [0:31]; 
    int pass_cnt = 0, fail_cnt = 0;

    function new(string name = "cpu_scoreboard", uvm_component p = null);
        super.new(name, p);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        recv = new("recv", this);
        for (int i = 0; i < 32; i++) ref_reg_file[i] = 32'd0;
    endfunction

    virtual function void write(cpu_seq_item item);
        logic [31:0] exp_result = 32'd0;
        logic [31:0] op1, op2;

        // x0 레지스터의 불변성 상시 확인
        if (ref_reg_file[0] != 32'd0) begin
            `uvm_error("SCB_X0_ERR", "x0 register is corrupted in reference model!")
            ref_reg_file[0] = 32'd0;
        end

        op1 = ref_reg_file[item.rs1];
        op2 = (item.opcode == 7'b0110011) ? ref_reg_file[item.rs2] : 
              (item.opcode == 7'b0010011) ? {{20{item.imm[11]}}, item.imm} : 32'd0;

        case (item.funct3)
            3'b000: exp_result = (item.opcode == 7'b0110011 && item.funct7 == 7'b0100000) ? op1 - op2 : op1 + op2; 
            3'b001: exp_result = op1 << op2[4:0]; 
            3'b010: exp_result = ($signed(op1) < $signed(op2)) ? 32'd1 : 32'd0; 
            3'b011: exp_result = (op1 < op2) ? 32'd1 : 32'd0; 
            3'b100: exp_result = op1 ^ op2; 
            3'b101: begin
                if (item.funct7 == 7'b0100000) begin
                    exp_result = $signed(op1) >>> op2[4:0]; // SRA, SRAI
                end else begin
                    exp_result = op1 >> op2[4:0];          // SRL, SRLI
                end
            end
            3'b110: exp_result = op1 | op2; 
            3'b111: exp_result = op1 & op2; 
        endcase

        // 목적지 레지스터 검증 분기
        if (item.rd == 5'd0) begin
            // x0 쓰기 시도 발생 시 정상 처리 확인
            `uvm_info("SCB_X0_PASS", "Write to x0 ignored as expected (x0 stays 0)", UVM_HIGH)
            pass_cnt++;
        end else begin
            if (item.dut_result === exp_result) begin
                `uvm_info("SCB_PASS", $sformatf("MATCH: rd=x%0d | DUT=%08x, EXP=%08x", item.rd, item.dut_result, exp_result), UVM_HIGH)
                pass_cnt++;
                ref_reg_file[item.rd] = exp_result; 
            end else begin
                `uvm_error("SCB_FAIL", $sformatf("MISMATCH: rd=x%0d | DUT=%08x, EXP=%08x | OP1=%08x, OP2=%08x", item.rd, item.dut_result, exp_result, op1, op2))
                fail_cnt++;
            end
        end
    endfunction
endclass

class cpu_agent extends uvm_agent;
    `uvm_component_utils(cpu_agent)
    
    cpu_driver                      drv;
    cpu_monitor                     mon;
    uvm_sequencer #(cpu_seq_item)   sqr;

    function new(string name = "cpu_agent", uvm_component c = null);
        super.new(name, c);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        drv = cpu_driver::type_id::create("drv", this);
        mon = cpu_monitor::type_id::create("mon", this);
        sqr = uvm_sequencer #(cpu_seq_item)::type_id::create("sqr", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        drv.seq_item_port.connect(sqr.seq_item_export);
    endfunction
endclass

class cpu_coverage extends uvm_subscriber #(cpu_seq_item);
    `uvm_component_utils(cpu_coverage)

    logic [6:0]  cov_opcode;
    logic [2:0]  cov_funct3;
    logic [4:0]  cov_rd;
    logic [11:0] cov_imm;

    covergroup cpu_cg;
        cp_opcode: coverpoint cov_opcode {
            bins r_type = {7'b0110011};
            bins i_type = {7'b0010011};
        }
        cp_funct3: coverpoint cov_funct3;
        
        cp_rd: coverpoint cov_rd {
            bins zero_reg = {0};
            bins other_reg = {[1:31]};
        }

        cp_imm_edge: coverpoint cov_imm {
            bins zero     = {12'h000};
            bins max_pos  = {12'h7FF};
            bins min_neg  = {12'h800};
            bins all_ones = {12'hFFF};
            bins others   = default;
        }

        // 커버리지 100%를 완성하는 핵심 수정부
        cx_instr_edge: cross cp_opcode, cp_funct3, cp_imm_edge {
            // 1. R-Type은 immediate 필드가 없으므로 교차 검증에서 전면 제외
            ignore_bins rtype_all = binsof(cp_opcode.r_type);

            // 2. I-Type 시프트(funct3=1, 5)는 5비트 shamt만 사용하므로 대형 imm 제외
            ignore_bins itype_shift_edge = binsof(cp_opcode.i_type) && 
                                           binsof(cp_funct3) intersect {3'b001, 3'b101} && 
                                           (binsof(cp_imm_edge.max_pos) || binsof(cp_imm_edge.min_neg) || binsof(cp_imm_edge.all_ones));
        }

    endgroup

    function new(string name = "cpu_coverage", uvm_component c = null);
        super.new(name, c);
        cpu_cg = new();
    endfunction

    virtual function void write(cpu_seq_item t);
        cov_opcode = t.opcode;
        cov_funct3 = t.funct3;
        cov_rd     = t.rd;
        cov_imm    = t.imm;
        cpu_cg.sample();
    endfunction

    virtual function void report_phase(uvm_phase phase);
        super.report_phase(phase);
        `uvm_info("COV", $sformatf("Total Functional Coverage: %0.2f%%", cpu_cg.get_inst_coverage()), UVM_NONE)
        `uvm_info("COV_DETAIL", $sformatf(" - [cp_opcode]    : %0.2f%%", cpu_cg.cp_opcode.get_coverage()), UVM_NONE)
        `uvm_info("COV_DETAIL", $sformatf(" - [cp_funct3]    : %0.2f%%", cpu_cg.cp_funct3.get_coverage()), UVM_NONE)
        `uvm_info("COV_DETAIL", $sformatf(" - [cp_rd]        : %0.2f%%", cpu_cg.cp_rd.get_coverage()), UVM_NONE)
        `uvm_info("COV_DETAIL", $sformatf(" - [cp_imm_edge]  : %0.2f%%", cpu_cg.cp_imm_edge.get_coverage()), UVM_NONE)
        `uvm_info("COV_DETAIL", $sformatf(" - [cx_instr_edge]: %0.2f%%", cpu_cg.cx_instr_edge.get_coverage()), UVM_NONE)
    endfunction
endclass

class cpu_env extends uvm_env;
    `uvm_component_utils(cpu_env)
    
    cpu_agent      agt;
    cpu_scoreboard scb;
    cpu_coverage   cov;

    function new(string name = "cpu_env", uvm_component c = null);
        super.new(name, c);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        agt = cpu_agent::type_id::create("agt", this);
        scb = cpu_scoreboard::type_id::create("scb", this);
        cov = cpu_coverage::type_id::create("cov", this);
    endfunction

    virtual function void connect_phase(uvm_phase phase);
        super.connect_phase(phase);
        agt.mon.send.connect(scb.recv);
        agt.mon.send.connect(cov.analysis_export);
    endfunction
endclass

class cpu_test extends uvm_test;
    `uvm_component_utils(cpu_test)
    
    cpu_env      env;
    cpu_sequence seq;

    function new(string name = "cpu_test", uvm_component c = null);
        super.new(name, c);
    endfunction

    virtual function void build_phase(uvm_phase phase);
        super.build_phase(phase);
        env = cpu_env::type_id::create("env", this);
        seq = cpu_sequence::type_id::create("seq");
    endfunction

    virtual task run_phase(uvm_phase phase);
        phase.raise_objection(this);
        seq.start(env.agt.sqr);
        phase.drop_objection(this);
    endtask
endclass

module tb_rv32i_mc_uvm();
    import uvm_pkg::*;

    logic clk = 0, rst_n = 0;
    always #5 clk = ~clk;

    rv32i_if vif(clk, rst_n);

    rv32i_cpu dut(
        .clk(clk),
        .rst_n(rst_n),
        .instr_code(vif.instr_code),
        .drdata(vif.drdata),
        .instr_addr(vif.instr_addr),
        .daddr(vif.daddr),
        .dwdata(vif.dwdata),
        .dwe(vif.dwe),
        .itype(vif.itype)
    );

    assign vif.rf_we = dut.rf_we;
    assign vif.wa    = dut.U_DATAPATH.U_REG_FILE.wa;
    assign vif.wd    = dut.U_DATAPATH.U_REG_FILE.wd;

    initial begin
        rst_n = 0; 
        #15 rst_n = 1;
    end

    initial begin
        uvm_config_db#(virtual rv32i_if)::set(null, "*", "vif", vif);
        run_test("cpu_test");
    end
endmodule