`timescale 1ns / 1ps

`include "uvm_macros.svh"
import uvm_pkg::*;

interface fifo_if(input logic clk);
    logic reset;
    logic push;
    logic pop;
    logic [15:0] wdata;
    logic [15:0] rdata;
    logic full;
    logic empty;
endinterface


class fifo_seq_item extends uvm_sequence_item;

    logic reset;

    rand logic push;
    rand logic pop;
    rand logic [15:0] wdata;

    logic [15:0] rdata;
    logic full;
    logic empty;

    `uvm_object_utils_begin(fifo_seq_item)
        `uvm_field_int(reset, UVM_DEFAULT)
        `uvm_field_int(push,  UVM_DEFAULT)
        `uvm_field_int(pop,   UVM_DEFAULT)
        `uvm_field_int(wdata, UVM_DEFAULT)
        `uvm_field_int(rdata, UVM_DEFAULT)
        `uvm_field_int(full,  UVM_DEFAULT)
        `uvm_field_int(empty, UVM_DEFAULT)
    `uvm_object_utils_end

    function new(string name = "fifo_seq_item");
        super.new(name);
    endfunction

    function string c2string(string name);
        return $sformatf(
            "[%s] reset=%0d push=%0d pop=%0d wdata=%04h rdata=%04h full=%0d empty=%0d",
            name, reset, push, pop, wdata, rdata, full, empty
        );
    endfunction

endclass


class fifo_reset_sequence extends uvm_sequence #(fifo_seq_item);

    `uvm_object_utils(fifo_reset_sequence)

    fifo_seq_item f_item;

    function new(string name = "fifo_reset_sequence");
        super.new(name);
    endfunction

    virtual task body();

        f_item = fifo_seq_item::type_id::create("reset_on_item");

        start_item(f_item);
        f_item.reset = 1'b1;
        f_item.push  = 1'b0;
        f_item.pop   = 1'b0;
        f_item.wdata = 16'h0000;
        finish_item(f_item);

        f_item = fifo_seq_item::type_id::create("reset_off_item");

        start_item(f_item);
        f_item.reset = 1'b0;
        f_item.push  = 1'b0;
        f_item.pop   = 1'b0;
        f_item.wdata = 16'h0000;
        finish_item(f_item);

    endtask

endclass


class fifo_normal_sequence extends uvm_sequence #(fifo_seq_item);

    `uvm_object_utils(fifo_normal_sequence)

    fifo_seq_item f_item;

    function new(string name = "fifo_normal_sequence");
        super.new(name);
    endfunction

    virtual task body();

        repeat (4) begin
            f_item = fifo_seq_item::type_id::create("normal_push_item");

            start_item(f_item);

            if (!f_item.randomize() with {
                push == 1;
                pop  == 0;
            })
                `uvm_fatal("NORMAL_SEQ", "Randomize Failed")

            f_item.reset = 0;

            finish_item(f_item);
        end

        repeat (4) begin
            f_item = fifo_seq_item::type_id::create("normal_pop_item");

            start_item(f_item);

            if (!f_item.randomize() with {
                push == 0;
                pop  == 1;
            })
                `uvm_fatal("NORMAL_SEQ", "Randomize Failed")

            f_item.reset = 0;

            finish_item(f_item);
        end

    endtask

endclass


class fifo_push_only_sequence extends uvm_sequence #(fifo_seq_item);

    `uvm_object_utils(fifo_push_only_sequence)

    fifo_seq_item f_item;

    function new(string name = "fifo_push_only_sequence");
        super.new(name);
    endfunction

    virtual task body();

        repeat (8) begin
            f_item = fifo_seq_item::type_id::create("push_only_item");

            start_item(f_item);

            if (!f_item.randomize() with {
                push == 1;
                pop  == 0;
            })
                `uvm_fatal("PUSH_ONLY_SEQ", "Randomize Failed")

            f_item.reset = 0;

            finish_item(f_item);
        end

    endtask

endclass


class fifo_pop_only_sequence extends uvm_sequence #(fifo_seq_item);

    `uvm_object_utils(fifo_pop_only_sequence)

    fifo_seq_item f_item;

    function new(string name = "fifo_pop_only_sequence");
        super.new(name);
    endfunction

    virtual task body();

        repeat (8) begin
            f_item = fifo_seq_item::type_id::create("pop_only_item");

            start_item(f_item);

            if (!f_item.randomize() with {
                push == 0;
                pop  == 1;
            })
                `uvm_fatal("POP_ONLY_SEQ", "Randomize Failed")

            f_item.reset = 0;

            finish_item(f_item);
        end

    endtask

endclass


class fifo_edge_sequence extends uvm_sequence #(fifo_seq_item);

    `uvm_object_utils(fifo_edge_sequence)

    fifo_seq_item f_item;

    function new(string name = "fifo_edge_sequence");
        super.new(name);
    endfunction

    virtual task send_fixed(
        bit push_v,
        bit pop_v,
        logic [15:0] data_v
    );

        f_item = fifo_seq_item::type_id::create("edge_item");

        start_item(f_item);

        f_item.reset = 0;
        f_item.push  = push_v;
        f_item.pop   = pop_v;
        f_item.wdata = data_v;

        finish_item(f_item);

    endtask

    virtual task body();

        send_fixed(0, 0, 16'h0000);
        send_fixed(0, 1, 16'h0000);

        send_fixed(1, 0, 16'h0000);
        send_fixed(0, 1, 16'h0000);

        send_fixed(1, 1, 16'hFFFF);

        send_fixed(0, 0, 16'h0000);
        send_fixed(1, 0, 16'h1000);
        send_fixed(0, 1, 16'h0000);
        send_fixed(1, 1, 16'h8000);

        for (int i = 0; i < 7; i++) begin
            send_fixed(1, 0, 16'hC000 + i);
        end

        send_fixed(0, 0, 16'h0000);
        send_fixed(1, 0, 16'hDEAD);
        send_fixed(0, 1, 16'h0000);
        send_fixed(1, 0, 16'hBEEF);
        send_fixed(1, 1, 16'h1234);

    endtask

endclass


class fifo_random_sequence extends uvm_sequence #(fifo_seq_item);

    `uvm_object_utils(fifo_random_sequence)

    fifo_seq_item f_item;

    function new(string name = "fifo_random_sequence");
        super.new(name);
    endfunction

    virtual task body();

        repeat (100) begin
            f_item = fifo_seq_item::type_id::create("random_item");

            start_item(f_item);

            if (!f_item.randomize())
                `uvm_fatal("RANDOM_SEQ", "Randomize Failed")

            f_item.reset = 0;

            finish_item(f_item);
        end

    endtask

endclass


class fifo_driver extends uvm_driver #(fifo_seq_item);

    `uvm_component_utils(fifo_driver)

    virtual fifo_if f_if;
    fifo_seq_item f_item;

    function new(
        string name = "fifo_driver",
        uvm_component parent = null
    );
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);

        super.build_phase(phase);

        if (!uvm_config_db #(virtual fifo_if)::get(
            this,
            "",
            "f_if",
            f_if
        ))
            `uvm_fatal("FIFO_DRV", "Can't access virtual interface")

    endfunction

    virtual task run_phase(uvm_phase phase);

        super.run_phase(phase);

        forever begin

            seq_item_port.get_next_item(f_item);

            @(negedge f_if.clk);

            f_if.reset <= f_item.reset;
            f_if.push  <= f_item.push;
            f_if.pop   <= f_item.pop;
            f_if.wdata <= f_item.wdata;

            seq_item_port.item_done();

        end

    endtask

endclass


class fifo_monitor extends uvm_monitor;

    `uvm_component_utils(fifo_monitor)

    uvm_analysis_port #(fifo_seq_item) send;

    virtual fifo_if f_if;
    fifo_seq_item f_item;

    function new(
        string name = "fifo_monitor",
        uvm_component parent = null
    );
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);

        super.build_phase(phase);

        if (!uvm_config_db #(virtual fifo_if)::get(
            this,
            "",
            "f_if",
            f_if
        ))
            `uvm_fatal("FIFO_MON", "Can't access virtual interface")

        send = new("send", this);

    endfunction

    virtual task run_phase(uvm_phase phase);

        super.run_phase(phase);

        forever begin

            f_item = fifo_seq_item::type_id::create("monitor_item");

            @(posedge f_if.clk);
            #1;

            f_item.reset = f_if.reset;
            f_item.push  = f_if.push;
            f_item.pop   = f_if.pop;
            f_item.wdata = f_if.wdata;
            f_item.rdata = f_if.rdata;
            f_item.full  = f_if.full;
            f_item.empty = f_if.empty;

            send.write(f_item);

        end

    endtask

endclass


class fifo_agent extends uvm_agent;

    `uvm_component_utils(fifo_agent)

    fifo_driver fifo_drv;
    fifo_monitor fifo_mon;
    uvm_sequencer #(fifo_seq_item) fifo_sqr;

    function new(
        string name = "fifo_agent",
        uvm_component parent = null
    );
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);

        super.build_phase(phase);

        fifo_drv = fifo_driver::type_id::create("fifo_drv", this);
        fifo_mon = fifo_monitor::type_id::create("fifo_mon", this);
        fifo_sqr = uvm_sequencer #(fifo_seq_item)::type_id::create(
            "fifo_sqr",
            this
        );

    endfunction

    virtual function void connect_phase(uvm_phase phase);

        super.connect_phase(phase);

        fifo_drv.seq_item_port.connect(
            fifo_sqr.seq_item_export
        );

    endfunction

endclass


class fifo_scoreboard extends uvm_scoreboard;

    `uvm_component_utils(fifo_scoreboard)

    uvm_analysis_imp #(fifo_seq_item, fifo_scoreboard) recv;

    logic [15:0] fifo_buffer[0:7];

    int sb_wptr  = 0;
    int sb_rptr  = 0;
    int sb_count = 0;

    logic [15:0] expected_rdata;

    int pass_cnt = 0;
    int fail_cnt = 0;

    function new(
        string name = "fifo_scoreboard",
        uvm_component parent = null
    );
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);

        super.build_phase(phase);

        recv = new("recv", this);
        expected_rdata = 16'h0000;

    endfunction

    virtual function void write(fifo_seq_item f_item);

        bit transaction_pass;
        bit pre_full;
        bit pre_empty;
        bit write_accept;
        bit read_accept;
        bit expected_full;
        bit expected_empty;

        transaction_pass = 1'b1;

        if (f_item.reset) begin

            sb_wptr  = 0;
            sb_rptr  = 0;
            sb_count = 0;

            expected_rdata = 16'h0000;

            if (f_item.empty !== 1'b1) begin
                `uvm_error("SCB", "RESET FAIL : empty must be 1")
                transaction_pass = 1'b0;
            end

            if (f_item.full !== 1'b0) begin
                `uvm_error("SCB", "RESET FAIL : full must be 0")
                transaction_pass = 1'b0;
            end

            if (f_item.rdata !== 16'h0000) begin
                `uvm_error(
                    "SCB",
                    $sformatf(
                        "RESET RDATA FAIL : rdata = %04h",
                        f_item.rdata
                    )
                )
                transaction_pass = 1'b0;
            end

        end

        else begin

            pre_full  = (sb_count == 8);
            pre_empty = (sb_count == 0);

            write_accept = f_item.push && !pre_full;
            read_accept  = f_item.pop  && !pre_empty;

            if (read_accept) begin

                expected_rdata = fifo_buffer[sb_rptr];

                if (sb_rptr == 7)
                    sb_rptr = 0;
                else
                    sb_rptr++;

            end

            if (write_accept) begin

                fifo_buffer[sb_wptr] = f_item.wdata;

                if (sb_wptr == 7)
                    sb_wptr = 0;
                else
                    sb_wptr++;

            end

            case ({write_accept, read_accept})

                2'b10: sb_count++;
                2'b01: sb_count--;
                default: sb_count = sb_count;

            endcase

            expected_full  = (sb_count == 8);
            expected_empty = (sb_count == 0);

            if (f_item.rdata !== expected_rdata) begin

                `uvm_error(
                    "SCB",
                    $sformatf(
                        "RDATA FAIL : expected=%04h actual=%04h",
                        expected_rdata,
                        f_item.rdata
                    )
                )

                transaction_pass = 1'b0;

            end

            if (f_item.full !== expected_full) begin

                `uvm_error(
                    "SCB",
                    $sformatf(
                        "FULL FAIL : expected=%0d actual=%0d sb_count=%0d",
                        expected_full,
                        f_item.full,
                        sb_count
                    )
                )

                transaction_pass = 1'b0;

            end

            if (f_item.empty !== expected_empty) begin

                `uvm_error(
                    "SCB",
                    $sformatf(
                        "EMPTY FAIL : expected=%0d actual=%0d sb_count=%0d",
                        expected_empty,
                        f_item.empty,
                        sb_count
                    )
                )

                transaction_pass = 1'b0;

            end

        end

        if (transaction_pass) begin

            pass_cnt++;

            `uvm_info(
                "SCB",
                $sformatf(
                    "PASS push=%0d pop=%0d wdata=%04h rdata=%04h full=%0d empty=%0d sb_count=%0d",
                    f_item.push,
                    f_item.pop,
                    f_item.wdata,
                    f_item.rdata,
                    f_item.full,
                    f_item.empty,
                    sb_count
                ),
                UVM_HIGH
            )

        end

        else begin

            fail_cnt++;

            `uvm_info(
                "SCB",
                f_item.c2string("FAIL"),
                UVM_NONE
            )

        end

    endfunction

    virtual function void report_phase(uvm_phase phase);

        super.report_phase(phase);

        `uvm_info(
            "SCB",
            $sformatf("PASS COUNT = %0d", pass_cnt),
            UVM_NONE
        )

        `uvm_info(
            "SCB",
            $sformatf("FAIL COUNT = %0d", fail_cnt),
            UVM_NONE
        )

    endfunction

endclass


class fifo_coverage extends uvm_subscriber #(fifo_seq_item);

    `uvm_component_utils(fifo_coverage)

    fifo_seq_item f_item;

    covergroup fifo_cg;

        cp_push : coverpoint f_item.push;
        cp_pop  : coverpoint f_item.pop;

        cp_operation : coverpoint {
            f_item.push,
            f_item.pop
        };

        cp_full  : coverpoint f_item.full;
        cp_empty : coverpoint f_item.empty;

    endgroup

    function new(
        string name = "fifo_coverage",
        uvm_component parent = null
    );

        super.new(name, parent);

        fifo_cg = new();

    endfunction

    virtual function void write(fifo_seq_item t);

        f_item = t;

        if (!f_item.reset)
            fifo_cg.sample();

    endfunction

    virtual function void report_phase(uvm_phase phase);

        super.report_phase(phase);

        `uvm_info(
            "COV",
            $sformatf(
                "FIFO COVERAGE = %.1f%%",
                fifo_cg.get_coverage()
            ),
            UVM_NONE
        )

    endfunction

endclass


class fifo_environment extends uvm_env;

    `uvm_component_utils(fifo_environment)

    fifo_agent fifo_agt;
    fifo_scoreboard fifo_scb;
    fifo_coverage fifo_cov;

    function new(
        string name = "fifo_environment",
        uvm_component parent = null
    );
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);

        super.build_phase(phase);

        fifo_agt = fifo_agent::type_id::create("fifo_agt", this);
        fifo_scb = fifo_scoreboard::type_id::create("fifo_scb", this);
        fifo_cov = fifo_coverage::type_id::create("fifo_cov", this);

    endfunction

    virtual function void connect_phase(uvm_phase phase);

        super.connect_phase(phase);

        fifo_agt.fifo_mon.send.connect(
            fifo_scb.recv
        );

        fifo_agt.fifo_mon.send.connect(
            fifo_cov.analysis_export
        );

    endfunction

endclass


class fifo_test extends uvm_test;

    `uvm_component_utils(fifo_test)

    fifo_environment fifo_env;

    fifo_reset_sequence reset_seq;
    fifo_normal_sequence normal_seq;
    fifo_push_only_sequence push_seq;
    fifo_pop_only_sequence pop_seq;
    fifo_edge_sequence edge_seq;
    fifo_random_sequence random_seq;

    virtual fifo_if f_if;

    function new(
        string name = "fifo_test",
        uvm_component parent = null
    );
        super.new(name, parent);
    endfunction

    virtual function void build_phase(uvm_phase phase);

        super.build_phase(phase);

        fifo_env = fifo_environment::type_id::create(
            "fifo_env",
            this
        );

        reset_seq = fifo_reset_sequence::type_id::create("reset_seq");
        normal_seq = fifo_normal_sequence::type_id::create("normal_seq");
        push_seq = fifo_push_only_sequence::type_id::create("push_seq");
        pop_seq = fifo_pop_only_sequence::type_id::create("pop_seq");
        edge_seq = fifo_edge_sequence::type_id::create("edge_seq");
        random_seq = fifo_random_sequence::type_id::create("random_seq");

        if (!uvm_config_db #(virtual fifo_if)::get(
            this,
            "",
            "f_if",
            f_if
        ))
            `uvm_fatal("FIFO_TEST", "Can't access virtual interface")

    endfunction

    virtual task run_phase(uvm_phase phase);

        super.run_phase(phase);

        phase.raise_objection(this);

        reset_seq.start(fifo_env.fifo_agt.fifo_sqr);

        normal_seq.start(fifo_env.fifo_agt.fifo_sqr);

        reset_seq.start(fifo_env.fifo_agt.fifo_sqr);

        push_seq.start(fifo_env.fifo_agt.fifo_sqr);

        pop_seq.start(fifo_env.fifo_agt.fifo_sqr);

        reset_seq.start(fifo_env.fifo_agt.fifo_sqr);

        edge_seq.start(fifo_env.fifo_agt.fifo_sqr);

        reset_seq.start(fifo_env.fifo_agt.fifo_sqr);

        random_seq.start(fifo_env.fifo_agt.fifo_sqr);

        repeat (2)
            @(posedge f_if.clk);

        #1;

        phase.drop_objection(this);

    endtask

endclass


module tb_fifo_uvm;

    logic clk = 0;

    always #5 clk = ~clk;

    fifo_if f_if(clk);

    fifo #(
        .DATA_WIDTH (16),
        .DEPTH      (8)
    ) dut (
        .clk   (clk),
        .reset (f_if.reset),
        .push  (f_if.push),
        .pop   (f_if.pop),
        .wdata (f_if.wdata),
        .rdata (f_if.rdata),
        .full  (f_if.full),
        .empty (f_if.empty)
    );

    initial begin

        f_if.reset = 1'b1;
        f_if.push  = 1'b0;
        f_if.pop   = 1'b0;
        f_if.wdata = 16'h0000;

        uvm_config_db #(virtual fifo_if)::set(
            null,
            "*",
            "f_if",
            f_if
        );

        run_test("fifo_test");

    end

    initial begin

        $fsdbDumpfile("wave.fsdb");
        $fsdbDumpvars(0, tb_fifo_uvm);

    end

endmodule
