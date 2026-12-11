ARG BASE=asic-agent-bench-physical:local
ARG RTL=asic-agent-bench-rtl:local
FROM ${RTL} AS harness
FROM ${BASE}
COPY --from=harness /opt/bench-node/ /opt/bench-node/
COPY --from=harness /root/.nvm/nvm.sh /root/.nvm/nvm.sh
COPY --from=harness /usr/bin/rg /usr/local/bin/rg
ENV PATH="/opt/bench-node/bin:${PATH}"
