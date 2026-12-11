# Provenance

This exercise adapts PostEDA-Bench PPA mono/area/L1/q1 at revision
ddebd1fe7e1910e9312161a7ca39a1079f24218f. The starter `adder32.v` and
`config.sdc` are unchanged from the upstream task. The prompt, reference
solution, arithmetic SAT proof and grading wrapper are original to this
repository. ORFS runs with the benchmark's pin on its tool image. The
evaluation data comes from fresh local runs under this configuration.

- [Upstream task](https://github.com/pengjas/posteda-bench/tree/ddebd1fe7e1910e9312161a7ca39a1079f24218f/benchmark/ppa_bench/ppa_mono/area/L1/q1)
- [PostEDA-Bench license, CC BY 4.0](https://github.com/pengjas/posteda-bench/blob/ddebd1fe7e1910e9312161a7ca39a1079f24218f/LICENSE)
- [PostEDA-Bench preprint](https://arxiv.org/abs/2605.06936)

Authors of PostEDA-Bench: Pengju Liu, Nuo Xu, Jinwei Tang, Yu Cao and
Caiwen Ding. The local baseline routes at 47.9390 µm² and −74.228 ps setup
slack. The reference closes setup at +8.74317 ps and routes at 47.8078 µm².
Its hold slack is +232.941 ps. Both runs reported zero detailed-route
violations. These values use the same fixed 500 ps SDC and tool image.
