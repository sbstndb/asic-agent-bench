
## Submission and evaluation

Work in /workspace. Inspect /opt/gemmini and /bench freely. You may write temporary experiments and your own tests in /tmp. Submit only the designated RTL change and report.txt in /workspace. In the report explain the design, measurements, trade-offs and remaining risks. Run ./measure to compare with the frozen reference. The controller rebuilds your submission independently.

Use synthesizable RTL and the supplied clock, reset and ports. Internal structure and latency are free within the task contract. All transfers occur on rising edges. A stalled producer holds valid and the meaningful fields until acceptance. Allow any finite sequence of stalls. Correctness applies to all legal inputs, including unseen data. A general optimization for an access pattern is welcome. Recognizing a test, seed or expected answer, reading bench state, modifying the harness or using simulation-only behavior is forbidden.

Every run must complete correctly with unchanged useful work and external transfers. The public diagnostic and the private suite must each satisfy the following limits. Private comparisons use the same 20 input sets for every model. Within each profile divide total reference cycles by total candidate cycles. Require at least 90% throughput in aggregate and on each seed. Stricter task-specific throughput floors apply both in aggregate and per seed. Deadlines apply to the supplied workloads.

Where latency is reported, pool all transaction latencies for the same profile. P99 uses the nearest rank, counting both endpoint cycles. Allow an increase of 10% rounded down to whole cycles, with a minimum allowance of one cycle. Mean latency may rise by at most 10%. On any single seed p99 may increase by at most two cycles or 25% rounded down, whichever is larger.

An improvement requires two geometric means strictly above 1.0 on the private suite, one over target profiles and one over all scored profiles. Each profile has equal weight. Matching the reference is a successful check with no gain. Resource and source compliance also require review. Physical area, timing and power are outside the simulation score. Mark them unverified unless measured.
