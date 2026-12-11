#!/usr/bin/env bash
# The base guest must already contain Docker, Harbor and the two bench images.
set -euo pipefail
if [[ $# != 5 ]]; then
    echo "Usage: $0 BASE.qcow2 TASK HARNESS MODEL OUTPUT" >&2
    exit 2
fi
root=$(cd "$(dirname "$0")/.." && pwd)
base=$(realpath "$1")
task=$2
agent=$3
model=$4
output=$(realpath -m "$5")
case "$agent" in
    claude-code|codex|pi|opencode) ;;
    *) echo "Unsupported harness: $agent" >&2; exit 2 ;;
esac
for tool in qemu-img qemu-system-x86_64 xorriso ssh ssh-keygen scp; do
    command -v "$tool" >/dev/null
done
mkdir "$output"
scratch=$(mktemp -d)
pid=
cleanup() {
    if [[ -n $pid ]]; then kill "$pid" 2>/dev/null || true; wait "$pid" || true; fi
    rm -rf "$scratch"
}
trap cleanup EXIT
python3 "$root/scripts/seal-task.py" "$task" "$scratch/task"
qemu-img create -f qcow2 -F qcow2 -b "$base" "$scratch/run.qcow2"
ssh-keygen -q -t ed25519 -N '' -f "$scratch/key"
cat > "$scratch/user-data" <<CLOUD
#cloud-config
users:
  - name: bench
    shell: /bin/bash
    groups: [docker]
    sudo: ALL=(ALL) NOPASSWD:ALL
    ssh_authorized_keys:
      - $(cat "$scratch/key.pub")
CLOUD
printf 'instance-id: %s\nlocal-hostname: asic-bench\n' "$(basename "$scratch")" > "$scratch/meta-data"
xorriso -as mkisofs -quiet -V cidata -J -R -o "$scratch/seed.iso" "$scratch/user-data" "$scratch/meta-data"
port=${BENCH_SSH_PORT:-22992}
qemu-system-x86_64 -accel "${BENCH_ACCEL:-kvm}" -m "${BENCH_RAM_MIB:-16384}" \
    -smp "${BENCH_VCPUS:-4}" -display none -serial "file:$output/serial.log" \
    -drive "file=$scratch/run.qcow2,if=virtio,format=qcow2" \
    -drive "file=$scratch/seed.iso,format=raw,media=cdrom,readonly=on" \
    -nic "user,model=virtio-net-pci,hostfwd=tcp:127.0.0.1:$port-:22" \
    > "$output/qemu.log" 2>&1 &
pid=$!
options=(-i "$scratch/key" -o BatchMode=yes -o ConnectTimeout=3 -o StrictHostKeyChecking=accept-new -o "UserKnownHostsFile=$scratch/known_hosts")
guest=bench@127.0.0.1
for ((attempt=0; attempt<120; attempt++)); do
    kill -0 "$pid"
    if ssh "${options[@]}" -p "$port" "$guest" true 2>/dev/null; then break; fi
    sleep 2
done
ssh "${options[@]}" -p "$port" "$guest" 'cloud-init status --wait && docker info >/dev/null'
scp "${options[@]}" -P "$port" -r "$scratch/task" "$guest:task"
# Copy only a dedicated benchmark credential file when supplied.
extra=()
if [[ -n ${BENCH_ENV_FILE:-} ]]; then
    scp "${options[@]}" -P "$port" "$BENCH_ENV_FILE" "$guest:bench.env"
    extra=(--env-file bench.env)
fi
printf -v command '%q ' harbor run -p task -e docker -a "$agent" -m "$model" \
    --artifact /workspace "${extra[@]}"
start=$(date +%s)
cpu_start=$(awk '{print $14+$15}' "/proc/$pid/stat")
set +e
ssh "${options[@]}" -p "$port" "$guest" "$command" > "$output/harbor.log" 2>&1
status=$?
set -e
cpu_end=$(awk '{print $14+$15}' "/proc/$pid/stat")
scp "${options[@]}" -P "$port" -r "$guest:jobs" "$output/jobs" || status=1
python3 - "$output" "$start" "$cpu_start" "$cpu_end" "$status" <<'PY'
import json
import os
from pathlib import Path
import sys
import time

output, start, cpu_start, cpu_end, status = sys.argv[1:]
data = {
    "wall_seconds_including_export": time.time() - int(start),
    "qemu_cpu_seconds": (int(cpu_end) - int(cpu_start)) / os.sysconf("SC_CLK_TCK"),
    "harbor_exit_status": int(status),
}
(Path(output) / "run.json").write_text(json.dumps(data, indent=2) + "\n")
PY
exit "$status"
