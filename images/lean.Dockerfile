FROM asic-agent-bench-rtl:local
COPY lean /opt/lean
ENV PATH="/opt/lean/bin:${PATH}"
RUN lean --version && command -v cadical
COPY runtime /opt/lean/lib/
RUN cadical --version && printf 'import Std.Tactic.BVDecide\nexample (b : BitVec 8) : b + b = b * 2 := by bv_decide\n' >/tmp/probe.lean \
    && lean -j1 /tmp/probe.lean && rm /tmp/probe.lean
