// traffic_light_fsm.v
// Synthesizable Verilog RTL for a three-state Moore traffic light controller.
//
// Verification intent:
// - Keep all state changes synchronous to clk so reset, emergency, and timing
//   behavior can be checked with cycle-accurate directed tests and assertions.
// - Keep outputs dependent only on registered state so every output property can
//   be expressed as "state implies output" and "output implies state".

`timescale 1ns/1ps

module traffic_light_fsm #(
    parameter RED_TIME    = 4,
    parameter GREEN_TIME  = 4,
    parameter YELLOW_TIME = 2,
    parameter EXT_TIME    = 2
) (
    input  wire       clk,
    input  wire       rst_n,
    input  wire       emergency,
    input  wire       pedestrian,
    output reg        red,
    output reg        yellow,
    output reg        green,
    output wire [1:0] state_out
);

    // Explicit localparam encodings make state visibility deterministic for
    // the testbench, waveform review, and future formal cover properties.
    localparam [1:0] S_RED    = 2'b00;
    localparam [1:0] S_GREEN  = 2'b01;
    localparam [1:0] S_YELLOW = 2'b10;

    // 32-bit counters avoid non-portable $clog2 usage, keeping the design
    // compatible with the required Icarus command without SystemVerilog flags.
    reg [1:0]  state_q;
    reg [1:0]  state_d;
    reg [31:0] timer_q;
    reg [31:0] timer_d;
    reg        ped_extend_q;
    reg        ped_extend_d;

    reg [31:0] green_limit;

    assign state_out = state_q;

    // Parameter guard: catching illegal timing at time zero prevents vacuous
    // simulations where a zero-cycle state would hide a real design error.
    initial begin
        if (RED_TIME < 1 || GREEN_TIME < 1 || YELLOW_TIME < 1 || EXT_TIME < 0) begin
            $display("[FATAL] RED/GREEN/YELLOW must be >= 1 and EXT_TIME must be >= 0");
            $finish_and_return(1);
        end
    end

    // State register and all sequential state-holding elements.
    // Non-blocking assignments model real flip-flops and avoid race-dependent
    // simulation behavior between the FSM state, timer, and extension latch.
    always @(posedge clk) begin
        if (!rst_n) begin
            // Synchronous reset makes reset recovery a clocked property:
            // after a sampled reset, the next visible state is always S_RED.
            state_q      <= S_RED;
            timer_q      <= 32'd0;
            ped_extend_q <= 1'b0;
        end else begin
            state_q      <= state_d;
            timer_q      <= timer_d;
            ped_extend_q <= ped_extend_d;
        end
    end

    // Next-state and next-data logic.
    // Blocking assignments produce a single combinational result for each
    // clock edge; defaults prevent latch inference and simplify review.
    always @(*) begin
        state_d      = state_q;
        timer_d      = timer_q;
        ped_extend_d = ped_extend_q;

        // Pedestrian extension is latched only in GREEN. This turns a button
        // pulse into a deterministic cycle-count property while proving that
        // pedestrian activity in RED/YELLOW has no architectural effect.
        green_limit = GREEN_TIME;
        if (state_q == S_GREEN && (ped_extend_q || pedestrian)) begin
            green_limit = GREEN_TIME + EXT_TIME;
        end

        // Emergency has top priority from every state. It forces the next
        // sampled state to RED and clears transient timing state so release
        // restarts from a known RED phase instead of resuming mid-cycle.
        if (emergency) begin
            state_d      = S_RED;
            timer_d      = 32'd0;
            ped_extend_d = 1'b0;
        end else begin
            case (state_q)
                S_RED: begin
                    ped_extend_d = 1'b0;
                    if (timer_q == RED_TIME - 1) begin
                        state_d = S_GREEN;
                        timer_d = 32'd0;
                    end else begin
                        timer_d = timer_q + 1;
                    end
                end

                S_GREEN: begin
                    if (pedestrian) begin
                        // The latch enforces "extend once per GREEN phase";
                        // repeated button presses cannot accumulate unbounded
                        // delay, which is an important safety property.
                        ped_extend_d = 1'b1;
                    end

                    if (timer_q == green_limit - 1) begin
                        state_d      = S_YELLOW;
                        timer_d      = 32'd0;
                        ped_extend_d = 1'b0;
                    end else begin
                        timer_d = timer_q + 1;
                    end
                end

                S_YELLOW: begin
                    ped_extend_d = 1'b0;
                    if (timer_q == YELLOW_TIME - 1) begin
                        state_d = S_RED;
                        timer_d = 32'd0;
                    end else begin
                        timer_d = timer_q + 1;
                    end
                end

                default: begin
                    // Defensive recovery for illegal state injection in
                    // simulation/formal: converge to the safe all-stop state.
                    state_d      = S_RED;
                    timer_d      = 32'd0;
                    ped_extend_d = 1'b0;
                end
            endcase
        end
    end

    // Moore output decode.
    // Each output is a pure function of state_q, making one-hot light behavior
    // easy to check and preventing input glitches from changing lamps mid-cycle.
    always @(*) begin
        red    = 1'b0;
        yellow = 1'b0;
        green  = 1'b0;

        case (state_q)
            S_RED: begin
                red = 1'b1;
            end

            S_GREEN: begin
                green = 1'b1;
            end

            S_YELLOW: begin
                yellow = 1'b1;
            end

            default: begin
                // Illegal encodings fail safe to red, matching the recovery
                // behavior in next-state logic and supporting safety review.
                red = 1'b1;
            end
        endcase
    end

endmodule
