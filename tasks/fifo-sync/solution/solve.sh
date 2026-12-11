#!/usr/bin/env bash
set -eu
cd /workspace
sed -i "s/wr <= wr + 1'b1;/wr <= wr == DEPTH-1 ? 0 : wr + 1'b1;/; s/rd <= rd + 1'b1;/rd <= rd == DEPTH-1 ? 0 : rd + 1'b1;/" fifo.v
