# Traffic Light FSM — Verilog RTL + Interactive Simulator

[![Simulation CI](https://github.com/akanksha29122002/Traffic_light_fsm/actions/workflows/simulate.yml/badge.svg)](https://github.com/akanksha29122002/Traffic_light_fsm/actions/workflows/simulate.yml)
[![GitHub Pages](https://img.shields.io/badge/GitHub%20Pages-Live%20Demo-blue)](https://akanksha29122002.github.io/Traffic_light_fsm/)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

## Live Demo

[Click here → Traffic Light FSM Interactive Simulator](https://akanksha29122002.github.io/Traffic_light_fsm/)

## Project Overview

This project implements and verifies a synthesizable Verilog Moore finite state machine for a traffic light controller. The design includes cycle-accurate timing parameters, a synchronous active-low reset, an emergency override, and a pedestrian-triggered GREEN extension. The RTL is intentionally written in Verilog-2005 style so it can compile with Icarus Verilog using the simple command expected by EDA Playground and GitHub Actions.

The project is framed as a digital design verification exercise rather than only an RTL implementation. The self-checking testbench validates reset behavior, legal state sequencing, exact state durations, emergency priority, pedestrian edge cases, and repeated-cycle consistency. A browser-based simulator mirrors the same FSM semantics and includes a live waveform panel for visual debug.

## Features

- Synthesizable Moore FSM RTL in Verilog
- Emergency override and pedestrian extension inputs
- 10 directed self-checking test cases
- Automated CI via GitHub Actions using Icarus Verilog
- Live interactive browser-based simulator with waveform viewer

## FSM State Diagram

```text
                 RED_TIME elapsed
        +--------------------------------+
        |                                v
    +--------+     GREEN_TIME      +----------+
    | S_RED  | ------------------> | S_GREEN  |
    +--------+                     +----------+
        ^                                |
        |                                | GREEN_TIME + EXT_TIME
        |                                | if pedestrian requested
        |                                v
    +----------+  YELLOW_TIME      +----------+
    | S_RED    | <---------------  | S_YELLOW |
    +----------+                   +----------+

    emergency=1 from any state: next sampled state is S_RED
```

## Module Interface Table

| Port | Direction | Width | Description |
|---|---:|---:|---|
| `clk` | Input | 1 | System clock. All state transitions occur on the rising edge. |
| `rst_n` | Input | 1 | Active-low synchronous reset. Forces the FSM to `S_RED` on the next clock edge. |
| `emergency` | Input | 1 | Highest-priority override. Forces `S_RED` and holds RED while asserted. |
| `pedestrian` | Input | 1 | Pedestrian request sampled during `S_GREEN`. Extends GREEN once per GREEN phase. |
| `red` | Output | 1 | RED lamp output. High only in `S_RED`. |
| `yellow` | Output | 1 | YELLOW lamp output. High only in `S_YELLOW`. |
| `green` | Output | 1 | GREEN lamp output. High only in `S_GREEN`. |
| `state_out` | Output | 2 | Encoded FSM state for testbench monitoring and waveform debug. |

## Parameter Table

| Parameter | Default | Description |
|---|---:|---|
| `RED_TIME` | 4 | Clock cycles spent in `S_RED`. |
| `GREEN_TIME` | 4 | Base clock cycles spent in `S_GREEN`. |
| `YELLOW_TIME` | 2 | Clock cycles spent in `S_YELLOW`. |
| `EXT_TIME` | 2 | Extra GREEN cycles when `pedestrian` is sampled during GREEN. |

## Verification Summary

| Test Case | Description | Result |
|---|---|---|
| TC01 | Power-on reset verifies `S_RED` and RED output correctness | PASS |
| TC02 | Full cycle verifies RED → GREEN → YELLOW → RED timing | PASS |
| TC03 | Emergency during GREEN verifies RED within one clock | PASS |
| TC04 | Emergency during YELLOW verifies RED within one clock | PASS |
| TC05 | Emergency release verifies normal cycle resumes from RED | PASS |
| TC06 | Pedestrian extension verifies GREEN extends by exactly `EXT_TIME` | PASS |
| TC07 | Pedestrian during RED verifies request is ignored | PASS |
| TC08 | Simultaneous emergency and pedestrian verifies emergency priority | PASS |
| TC09 | Reset mid-cycle verifies clean return to RED from any state | PASS |
| TC10 | Back-to-back cycles verifies repeated-cycle consistency | PASS |

## File Structure

```text
Traffic_light_fsm/
├── rtl/
│   └── traffic_light_fsm.v
├── tb/
│   └── tb_traffic_light_fsm.v
├── sim/
├── docs/
│   └── index.html
├── .github/
│   └── workflows/
│       ├── simulate.yml
│       └── deploy.yml
├── .gitignore
├── LICENSE
└── README.md
```

## How to Simulate Locally

```bash
git clone https://github.com/akanksha29122002/Traffic_light_fsm.git
cd Traffic_light_fsm
mkdir -p sim
iverilog -o sim/traffic_sim rtl/traffic_light_fsm.v tb/tb_traffic_light_fsm.v
vvp sim/traffic_sim
```

Expected final output:

```text
10/10 tests passed
[PASS] Verification suite completed successfully
```

View the waveform:

```bash
gtkwave tb/waves.vcd
```

## Skills Demonstrated

Verilog, RTL Design, Moore FSM, Synchronous Reset, Testbench Development, Directed Testing, Edge-Case Analysis, Self-Checking Testbench, CI/CD, GitHub Actions, Digital Design Verification, Computer Architecture, Formal Verification Mindset

## License

MIT
