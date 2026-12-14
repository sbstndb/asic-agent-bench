# GCD on GT2N and ASAP7

This experimental port uses the same [ORFS GCD RTL](https://github.com/The-OpenROAD-Project/OpenROAD-flow-scripts/blob/master/flow/designs/src/gcd/gcd.v)
as the budgeted PPA task. Both runs target 1 GHz at TT, 0.7 V and 25 °C,
with identical external timing budgets, 5 fF output loads and 25% target
utilization. The Liberty capacitance units differ by a factor of 1,000.
The [constraints](constraint.sdc) convert the load accordingly.

![GCD routing at the same scale on ASAP7 and GT2N](gcd.png)

The outlines show die footprints. The polygons are top-level M2–M5 drawing
layers from the final GDS files. They include frontside power wiring where
present. GT2N uses backside power. The image omits buried rails and higher metals.

| Measurement | ASAP7 RVT | GT2N W31 SVT |
|---|---:|---:|
| Standard-cell area at global route (µm²) | 45.6791 | 19.1359 |
| Estimated setup slack at global route (ps) | +145.761 | +384.844 |
| Estimated hold slack at global route (ps) | +5.148 | +0.054 |
| Detailed-route wire length (µm) | 1,020 | 700 |
| OpenROAD routing errors | 0 | 0 |
| Extracted final setup / hold (ps) | +169.556 / +8.499 | Unavailable |

[Machine-readable results](results.json) include the RTL hash. Compare area
before filler insertion because ORFS counts GT2N fill cells in its final
standard-cell total. Both flows generated GDS. Only ASAP7 produced SPEF.
The GT2N final timing report uses estimated parasitics. Its tiny hold margin
warrants further investigation. Router checks alone cannot establish
foundry signoff. This single-block experiment does not enter agent rankings.

## Reproduce

From the repository root, use the [pinned physical image](../../images/physical.Dockerfile).
Choose a fresh output directory. Runs are sequential with two CPUs and a
4 GiB limit each. The optional plot needs Python with Pillow and DejaVu Sans.

```sh
make physical-image
examples/gt2n/run.sh /tmp/gcd-pdk-trial
examples/gt2n/plot.sh /tmp/gcd-pdk-trial
```

The example uses the GT2N platform already packaged in OpenROAD Flow
Scripts, based on [Georgia Tech GT2N at 308b221](https://github.com/azadnaeemi/GT2N/tree/308b221b82e19199a9691f2f78cbc7ce981481ca).
The packaged platform has TT standard cells only and lacks the SRAM
views required by the 8×8 crossbar. Keep that task on ASAP7.
