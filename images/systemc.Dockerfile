FROM asic-agent-bench-rtl:local
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    g++ libsystemc-dev=2.3.4-3build1 && rm -rf /var/lib/apt/lists/*
