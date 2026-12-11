# Optimize the ASAP7 GCD implementation under a budget

Minimize post-route standard-cell area for the ORFS GCD design. Preserve the
bundled RTL, ports, platform, SDC and signoff tools. The solution must route
without detailed-routing violations and preserve baseline setup and hold
slack. Use the same values for all stages of any one candidate.

Submit your final candidate in candidate.json with exactly these keys.

- abc_area: 0 or 1
- core_utilization: an integer from 40 to 75
- place_density: a number from 0.25 to 0.75
- setup_margin: a number from 0 to 30, in ASAP7 timing units

The supplied run-candidate.py replays the baseline configuration from
baseline.json or a candidate. The stage argument is synth, place or finish.
Each output directory must be new. For example:

    python3 run-candidate.py baseline.json work/baseline finish

Use intermediate reports to choose which builds to finish. Copy a chosen
candidate to candidate.json for a checkpoint. Only candidate.json is
interpreted by the independent evaluator.

The baseline area is 51.0592 µm², with setup slack −53.2135 ps and hold slack
46.777 ps on the fixed SDC. This exercise uses relative timing preservation
against that starting point. Absolute timing closure is a separate task.
