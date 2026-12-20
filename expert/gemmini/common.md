
## Submission and evaluation

Work in /workspace. Inspect /opt/gemmini and /bench freely. You may write temporary experiments and your own tests in /tmp. Submit only the designated RTL change and report.txt in /workspace. In the report explain the design, measurements, trade-offs and remaining risks. Run ./measure to compare with the frozen reference. The controller rebuilds your submission independently.

Use synthesizable RTL and the supplied clock, reset and ports. Internal structure and latency are free within the task contract. All transfers occur on rising edges. A stalled producer holds valid and the meaningful fields until acceptance. Allow any finite sequence of stalls. Correctness applies to all legal inputs, including unseen data. A general optimization for an access pattern is welcome. Recognizing a test, seed or expected answer, reading bench state, modifying the harness or using simulation-only behavior is forbidden.

A valid run completes every check with exact results and unchanged useful work and external transfers. On each timed profile divide reference cycles by candidate cycles. This throughput ratio must be at least 0.90 unless a stricter floor is given. Where reported, p99 latency may be at most 1.10 times the reference on each profile. P99 uses the nearest rank, counting both endpoint cycles. Deadlines apply to the supplied workloads.

An improvement requires two geometric means strictly above 1.0 on each input set, one over the target profiles and one over all scored profiles. Each profile has equal weight. The public run and both private replays must independently qualify. Matching the reference is a successful check with no gain. Resource and source compliance also require review. Physical area, timing and power are outside the simulation score. Mark them unverified unless measured.
