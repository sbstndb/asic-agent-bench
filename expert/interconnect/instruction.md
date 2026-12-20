Optimize the existing PULP AXI crossbar for contention on a fixed 8-by-8 system. Deliver synthesizable SystemVerilog changes in existing axi/src files and a short report.txt explaining measurements, tradeoffs and risks. Leave the final design in place. The pinned project and documentation are in /opt/axi. External dependencies and fixtures are fixed.

## Contract

Preserve the public modules, parameters and effective configuration. The harness uses 32-bit addresses, 64-bit data, four-bit local IDs, three source-prefix bits, one user bit, eight transaction slots per port, eight contiguous 4 KiB regions starting at zero, CUT_ALL_AX, zero added pipeline stages and ATOPs disabled. Keep this configuration and its cuts intact. No new combinational input-output paths. Do not bypass configured storage, constrain the traffic, modify axi_pkg.sv, change dependencies, recognize workloads, use simulation-only shortcuts or specialize the RTL to particular addresses, port counts or seeds.

Preserve all AXI4 channels and sidebands, routing, IDs, response ordering, byte enables, independent address/data acceptance and burst boundaries. Payload and valid remain stable until ready. No drops, duplication, starvation or deadlocks under finite stalls. Keep support for existing configurations and legal traffic beyond the samples.

## Public feedback

Run ./measure before submitting. It builds with Verilator and runs 26 scenarios. The first build can take several minutes. Inspect /tmp/build.log on failure. The first 24 scenarios issue 128 reads per source with up to eight outstanding per source, reusing the same local ID. They cover separate banks, a shared bank, shifting hotspots and scattered addresses at 10, 25, 50, 75, 90 and 100 percent nominal injection per port. Two mixed cases combine four readers and four writers with four-beat INCR writes. Synthetic targets check routing and data, without coherent memory. Further tests vary addresses, IDs and stalls. Simulation has a 30,000-cycle watchdog for read streams and 20,000 for mixed traffic.

Compare identical useful work. Measure total cycles through final completion and nearest-rank p99 in cycles from first valid offer through response acceptance inclusive. Preserve separate-bank throughput in every case. Elsewhere retain at least 90% throughput. No p99 may increase over 10%. On the saturated static hotspot, the minimum divided by maximum source service over the first 512 target accepts must reach 0.95.

Improve both the target and overall factors beyond 1. Each scenario contributes the square root of the product of baseline/candidate cycles and baseline/candidate p99 (worst ratio across directions). Average geometrically. Target scenarios are hot, moving and both mixed cases. Report any regressions. Area growth should stay within 10% at fixed timing. Physical implementation, full protocol verification and all-family scoring remain separate and unverified in this simulation pilot.
