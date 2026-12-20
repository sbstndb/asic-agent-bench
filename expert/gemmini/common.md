
## Submission and evaluation

Edit only the designated file under rtl/ and write report.txt with the architecture, measured tradeoffs and unverified risks. Upstream Gemmini is in /opt/gemmini. These are isolated RTL pilots with fixed simulation adapters. Preserve synthesizability, interface, reset, every legal input and progress under finite stalls. No test recognition, hardcoded outputs, simulation shortcuts, hidden state outside the design or modifications to the environment, clocks, fixtures or reference. Report area and timing as unverified unless independently measured.

Run ./measure. Rows show baseline and candidate cycles and p99 where applicable. A case must retain at least 90% throughput and may increase p99 by at most 10%. Additional limits appear above. Compare equal useful work and external transfers. Aim to improve the geometric mean of baseline/candidate cycles on both target and overall profiles for each input set. Private runs vary data, offsets and/or stalls. All profiles must pass. Physical qualification is separate.
