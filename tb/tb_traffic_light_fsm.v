// tb_traffic_light_fsm.v
// Directed self-checking verification suite for traffic_light_fsm.

`timescale 1ns/1ps

module tb_traffic_light_fsm;

    localparam RED_TIME    = 4;
    localparam GREEN_TIME  = 4;
    localparam YELLOW_TIME = 2;
    localparam EXT_TIME    = 2;

    localparam [1:0] S_RED    = 2'b00;
    localparam [1:0] S_GREEN  = 2'b01;
    localparam [1:0] S_YELLOW = 2'b10;

    reg clk;
    reg rst_n;
    reg emergency;
    reg pedestrian;
    wire red;
    wire yellow;
    wire green;
    wire [1:0] state_out;

    integer tests_passed;
    integer tests_failed;
    integer current_test_failed;
    integer i;

    traffic_light_fsm #(
        .RED_TIME(RED_TIME),
        .GREEN_TIME(GREEN_TIME),
        .YELLOW_TIME(YELLOW_TIME),
        .EXT_TIME(EXT_TIME)
    ) dut (
        .clk(clk),
        .rst_n(rst_n),
        .emergency(emergency),
        .pedestrian(pedestrian),
        .red(red),
        .yellow(yellow),
        .green(green),
        .state_out(state_out)
    );

    initial begin
        clk = 1'b0;
        forever #5 clk = ~clk;
    end

    // Timing assertion intent for future SVA migration:
    // Assert: red=1 ONLY in S_RED.
    // Assert: green=1 ONLY in S_GREEN.
    // Assert: yellow=1 ONLY in S_YELLOW.
    // Assert: exactly one output high at any time.
    // Assert: emergency forces red within 1 clock cycle.
    task check_invariants;
        input [160*8-1:0] context;
        begin
            if ((red + yellow + green) !== 1) begin
                $display("[FAIL] invariant one-hot lights failed: %0s RYG=%b%b%b", context, red, yellow, green);
                current_test_failed = 1;
            end
            if (red && state_out !== S_RED) begin
                $display("[FAIL] invariant red-only-in-S_RED failed: %0s state=%b", context, state_out);
                current_test_failed = 1;
            end
            if (green && state_out !== S_GREEN) begin
                $display("[FAIL] invariant green-only-in-S_GREEN failed: %0s state=%b", context, state_out);
                current_test_failed = 1;
            end
            if (yellow && state_out !== S_YELLOW) begin
                $display("[FAIL] invariant yellow-only-in-S_YELLOW failed: %0s state=%b", context, state_out);
                current_test_failed = 1;
            end
        end
    endtask

    task expect_state;
        input [1:0] exp_state;
        input exp_red;
        input exp_yellow;
        input exp_green;
        input [160*8-1:0] context;
        begin
            #1;
            check_invariants(context);
            if (state_out !== exp_state || red !== exp_red || yellow !== exp_yellow || green !== exp_green) begin
                $display("[FAIL] %0s expected state=%b RYG=%b%b%b got state=%b RYG=%b%b%b",
                         context, exp_state, exp_red, exp_yellow, exp_green,
                         state_out, red, yellow, green);
                current_test_failed = 1;
            end
        end
    endtask

    task clock_and_expect;
        input [1:0] exp_state;
        input exp_red;
        input exp_yellow;
        input exp_green;
        input [160*8-1:0] context;
        begin
            @(posedge clk);
            expect_state(exp_state, exp_red, exp_yellow, exp_green, context);
        end
    endtask

    task reset_dut;
        begin
            rst_n = 1'b0;
            emergency = 1'b0;
            pedestrian = 1'b0;
            @(posedge clk);
            expect_state(S_RED, 1'b1, 1'b0, 1'b0, "reset sampled");
            @(posedge clk);
            expect_state(S_RED, 1'b1, 1'b0, 1'b0, "reset held");
            rst_n = 1'b1;
        end
    endtask

    task start_test;
        input [8*8-1:0] test_id;
        input [120*8-1:0] test_name;
        begin
            current_test_failed = 0;
            $display("---- %0s: %0s ----", test_id, test_name);
            reset_dut();
        end
    endtask

    task finish_test;
        input [8*8-1:0] test_id;
        input [120*8-1:0] test_name;
        begin
            if (current_test_failed) begin
                tests_failed = tests_failed + 1;
                $display("[FAIL] %0s %0s", test_id, test_name);
            end else begin
                tests_passed = tests_passed + 1;
                $display("[PASS] %0s %0s", test_id, test_name);
            end
        end
    endtask

    task step_full_nominal_cycle;
        begin
            for (i = 0; i < RED_TIME - 1; i = i + 1)
                clock_and_expect(S_RED, 1'b1, 1'b0, 1'b0, "RED duration");
            clock_and_expect(S_GREEN, 1'b0, 1'b0, 1'b1, "RED to GREEN");

            for (i = 0; i < GREEN_TIME - 1; i = i + 1)
                clock_and_expect(S_GREEN, 1'b0, 1'b0, 1'b1, "GREEN duration");
            clock_and_expect(S_YELLOW, 1'b0, 1'b1, 1'b0, "GREEN to YELLOW");

            for (i = 0; i < YELLOW_TIME - 1; i = i + 1)
                clock_and_expect(S_YELLOW, 1'b0, 1'b1, 1'b0, "YELLOW duration");
            clock_and_expect(S_RED, 1'b1, 1'b0, 1'b0, "YELLOW to RED");
        end
    endtask

    initial begin
        $dumpfile("tb/waves.vcd");
        $dumpvars(0, tb_traffic_light_fsm);

        tests_passed = 0;
        tests_failed = 0;
        rst_n = 1'b1;
        emergency = 1'b0;
        pedestrian = 1'b0;

        start_test("TC01", "Power-on reset");
        expect_state(S_RED, 1'b1, 1'b0, 1'b0, "TC01 reset output");
        finish_test("TC01", "Power-on reset");

        start_test("TC02", "Full cycle timing");
        step_full_nominal_cycle();
        finish_test("TC02", "Full cycle timing");

        start_test("TC03", "Emergency during GREEN");
        for (i = 0; i < RED_TIME - 1; i = i + 1)
            clock_and_expect(S_RED, 1'b1, 1'b0, 1'b0, "TC03 reach GREEN setup");
        clock_and_expect(S_GREEN, 1'b0, 1'b0, 1'b1, "TC03 in GREEN");
        emergency = 1'b1;
        clock_and_expect(S_RED, 1'b1, 1'b0, 1'b0, "TC03 emergency forces RED within one clock");
        finish_test("TC03", "Emergency during GREEN");

        start_test("TC04", "Emergency during YELLOW");
        for (i = 0; i < RED_TIME - 1; i = i + 1)
            clock_and_expect(S_RED, 1'b1, 1'b0, 1'b0, "TC04 red setup");
        clock_and_expect(S_GREEN, 1'b0, 1'b0, 1'b1, "TC04 green entry");
        for (i = 0; i < GREEN_TIME - 1; i = i + 1)
            clock_and_expect(S_GREEN, 1'b0, 1'b0, 1'b1, "TC04 green setup");
        clock_and_expect(S_YELLOW, 1'b0, 1'b1, 1'b0, "TC04 in YELLOW");
        emergency = 1'b1;
        clock_and_expect(S_RED, 1'b1, 1'b0, 1'b0, "TC04 emergency forces RED within one clock");
        finish_test("TC04", "Emergency during YELLOW");

        start_test("TC05", "Emergency release resumes from RED");
        emergency = 1'b1;
        clock_and_expect(S_RED, 1'b1, 1'b0, 1'b0, "TC05 emergency hold 1");
        clock_and_expect(S_RED, 1'b1, 1'b0, 1'b0, "TC05 emergency hold 2");
        emergency = 1'b0;
        for (i = 0; i < RED_TIME - 1; i = i + 1)
            clock_and_expect(S_RED, 1'b1, 1'b0, 1'b0, "TC05 RED restarts after release");
        clock_and_expect(S_GREEN, 1'b0, 1'b0, 1'b1, "TC05 normal cycle resumes");
        finish_test("TC05", "Emergency release resumes from RED");

        start_test("TC06", "Pedestrian extension");
        for (i = 0; i < RED_TIME - 1; i = i + 1)
            clock_and_expect(S_RED, 1'b1, 1'b0, 1'b0, "TC06 red setup");
        clock_and_expect(S_GREEN, 1'b0, 1'b0, 1'b1, "TC06 green entry");
        pedestrian = 1'b1;
        clock_and_expect(S_GREEN, 1'b0, 1'b0, 1'b1, "TC06 request captured");
        pedestrian = 1'b0;
        for (i = 0; i < GREEN_TIME + EXT_TIME - 2; i = i + 1)
            clock_and_expect(S_GREEN, 1'b0, 1'b0, 1'b1, "TC06 extended GREEN holds");
        clock_and_expect(S_YELLOW, 1'b0, 1'b1, 1'b0, "TC06 GREEN extended exactly EXT_TIME");
        finish_test("TC06", "Pedestrian extension");

        start_test("TC07", "Pedestrian during RED ignored");
        pedestrian = 1'b1;
        for (i = 0; i < RED_TIME - 1; i = i + 1)
            clock_and_expect(S_RED, 1'b1, 1'b0, 1'b0, "TC07 pedestrian ignored in RED");
        pedestrian = 1'b0;
        clock_and_expect(S_GREEN, 1'b0, 1'b0, 1'b1, "TC07 GREEN starts on normal timing");
        for (i = 0; i < GREEN_TIME - 1; i = i + 1)
            clock_and_expect(S_GREEN, 1'b0, 1'b0, 1'b1, "TC07 no extension");
        clock_and_expect(S_YELLOW, 1'b0, 1'b1, 1'b0, "TC07 no RED-request carryover");
        finish_test("TC07", "Pedestrian during RED ignored");

        start_test("TC08", "Emergency priority over pedestrian");
        for (i = 0; i < RED_TIME - 1; i = i + 1)
            clock_and_expect(S_RED, 1'b1, 1'b0, 1'b0, "TC08 red setup");
        clock_and_expect(S_GREEN, 1'b0, 1'b0, 1'b1, "TC08 green entry");
        emergency = 1'b1;
        pedestrian = 1'b1;
        clock_and_expect(S_RED, 1'b1, 1'b0, 1'b0, "TC08 emergency wins");
        emergency = 1'b0;
        pedestrian = 1'b0;
        for (i = 0; i < RED_TIME - 1; i = i + 1)
            clock_and_expect(S_RED, 1'b1, 1'b0, 1'b0, "TC08 restart RED after emergency");
        clock_and_expect(S_GREEN, 1'b0, 1'b0, 1'b1, "TC08 no pedestrian carryover");
        finish_test("TC08", "Emergency priority over pedestrian");

        start_test("TC09", "Reset mid-cycle");
        for (i = 0; i < RED_TIME - 1; i = i + 1)
            clock_and_expect(S_RED, 1'b1, 1'b0, 1'b0, "TC09 setup");
        clock_and_expect(S_GREEN, 1'b0, 1'b0, 1'b1, "TC09 in GREEN");
        rst_n = 1'b0;
        clock_and_expect(S_RED, 1'b1, 1'b0, 1'b0, "TC09 reset forces RED");
        rst_n = 1'b1;
        finish_test("TC09", "Reset mid-cycle");

        start_test("TC10", "Back-to-back cycles");
        step_full_nominal_cycle();
        step_full_nominal_cycle();
        step_full_nominal_cycle();
        finish_test("TC10", "Back-to-back cycles");

        $display("==================================================");
        $display("%0d/10 tests passed", tests_passed);
        if (tests_failed == 0 && tests_passed == 10) begin
            $display("[PASS] Verification suite completed successfully");
            $finish_and_return(0);
        end else begin
            $display("[FAIL] Verification suite detected %0d failing test(s)", tests_failed);
            $finish_and_return(1);
        end
    end

endmodule
