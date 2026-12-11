FROM asic-agent-bench-rtl:local AS runtime
ENV PATH="/opt/bench-node/bin:${PATH}"
RUN set -eu; \
    apt-get update; apt-get install -y --no-install-recommends ripgrep; \
    rm -rf /var/lib/apt/lists/*; \
    curl -fsSL --retry 3 https://nodejs.org/dist/v22.24.0/node-v22.24.0-linux-x64.tar.gz -o /tmp/node.tgz; \
    echo '041b90ba23e6cdf953295aa9eb437e4eba1e161eb492d52b63c1860ae428a463  /tmp/node.tgz' | sha256sum -c -; \
    mkdir -p /opt/bench-node /root/.nvm; \
    tar -xzf /tmp/node.tgz --strip-components=1 -C /opt/bench-node; rm /tmp/node.tgz; \
    echo 'export PATH=/opt/bench-node/bin:$PATH' > /root/.nvm/nvm.sh

FROM runtime AS rtl
ARG PACKAGE
ARG VERSION
RUN set -eu; \
    npm install --prefix /opt/bench-node -g --no-fund --no-audit "$PACKAGE@$VERSION"; \
    npm cache clean --force
