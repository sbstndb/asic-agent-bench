FROM openroad/orfs@sha256:c242a3ebec92678171c18912db989be5d3777c85bd842308c4f62dc114ab7782
USER root
RUN apt-get update && DEBIAN_FRONTEND=noninteractive apt-get install -y --no-install-recommends \
    iverilog python3 curl git sudo && rm -rf /var/lib/apt/lists/*
ENV ORFS_FLOW=/OpenROAD-flow-scripts/flow
