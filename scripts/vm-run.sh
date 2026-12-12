#!/usr/bin/env bash
# Run Harbor in a disposable guest or provision a reusable base guest.
set -euo pipefail
root=$(cd "$(dirname "$0")/.." && pwd)
prepare=0
acceleration=${BENCH_ACCEL:-kvm}
cpu_model=${BENCH_CPU_MODEL:-host}
if [[ $acceleration != kvm && -z ${BENCH_CPU_MODEL:-} ]]; then cpu_model=max; fi
if [[ $# == 3 && ( $1 == --preinstall || $1 == --add-systemc || $1 == --add-lean ) ]]; then
    prepare=3
    if [[ $1 == --add-systemc ]]; then prepare=4; fi
    if [[ $1 == --add-lean ]]; then prepare=5; fi
    base=$(realpath -e "$2")
    output=$(realpath -m "$3")
elif [[ $# == 2 && $1 == --resume-prepare ]]; then
    prepare=2
    output=$(realpath "$2")
elif [[ $# == 3 && $1 == --prepare ]]; then
    prepare=1
    base=$(realpath "$2")
    output=$(realpath -m "$3")
elif [[ $# == 5 ]]; then
    base=$(realpath "$1")
    task=$2
    agent=$3
    model=$4
    output=$(realpath -m "$5")
    eda_threads=${BENCH_EDA_THREADS:-2}
    if [[ ! $eda_threads =~ ^[1-9][0-9]*$ ]]; then
        echo "BENCH_EDA_THREADS must be a positive integer" >&2
        exit 2
    fi
    install_only=${BENCH_INSTALL_ONLY:-0}
    if [[ $install_only != 0 && $install_only != 1 ]]; then
        echo "BENCH_INSTALL_ONLY must be 0 or 1" >&2
        exit 2
    fi
    if (( install_only )) && [[ $agent == oracle ]]; then
        echo "Select a model harness for an install-only run" >&2
        exit 2
    fi
    agent_seconds=${BENCH_AGENT_SECONDS:-}
    if [[ -n $agent_seconds && ! $agent_seconds =~ ^[1-9][0-9]*$ ]]; then
        echo "BENCH_AGENT_SECONDS must be a positive integer" >&2
        exit 2
    fi
    case "$agent" in
        claude-code|codex|pi|opencode|oracle) ;;
        *) echo "Unsupported harness: $agent" >&2; exit 2 ;;
    esac
else
    echo "Usage: $0 BASE.qcow2 TASK HARNESS MODEL OUTPUT" >&2
    echo "       $0 --prepare UBUNTU-CLOUD.qcow2 OUTPUT" >&2
    echo "       $0 --resume-prepare OUTPUT" >&2
    echo "       $0 --add-lean FAST.qcow2 OUTPUT" >&2
    echo "       $0 --add-systemc FAST.qcow2 OUTPUT" >&2
    echo "       $0 --preinstall PREPARED.qcow2 OUTPUT" >&2
    exit 2
fi
for tool in qemu-img qemu-system-x86_64 xorriso ssh ssh-keygen scp; do
    if ! command -v "$tool" >/dev/null; then
        echo "Missing VM host dependency on PATH: $tool" >&2
        exit 127
    fi
done
if (( prepare != 2 )); then mkdir "$output"; fi
scratch=$(mktemp -d)
pid=
watchdog=
cleanup() {
    if [[ -n $watchdog ]]; then kill "$watchdog" 2>/dev/null || true; wait "$watchdog" || true; fi
    if [[ -n $pid ]]; then kill "$pid" 2>/dev/null || true; wait "$pid" || true; fi
    rm -rf "$scratch"
}
trap cleanup EXIT
if (( prepare )); then
    disk="$output/base.qcow2"
    if (( prepare >= 3 )); then
        qemu-img create -f qcow2 -F qcow2 -b "$base" "$disk"
        if (( prepare == 3 || prepare == 5 )); then qemu-img resize "$disk" +12G; fi
    elif (( prepare == 1 )); then
        qemu-img convert -f qcow2 -O qcow2 "$base" "$disk"
        qemu-img resize "$disk" "${BENCH_DISK_SIZE:-42G}"
    else
        test -f "$disk" && test -w "$disk"
    fi
else
    disk="$scratch/run.qcow2"
    python3 "$root/scripts/seal-task.py" "$task" "$scratch/task"
    if [[ $agent == oracle ]]; then
        cp -a "$root/tasks/$task/solution" "$scratch/task/solution"
    fi
    python3 - "$output" "$scratch/task" "$root" "$task" "$agent" "$model" "${BENCH_HARNESS_VERSION:-}" "$eda_threads" "$install_only" "$acceleration" "$cpu_model" <<'PROVENANCE'
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tomllib

out, sealed, root, task, harness, model, version, eda_threads, install_only, acceleration, cpu_model = sys.argv[1:]
sealed = Path(sealed)
files = {}
for path in sorted(sealed.rglob("*")):
    if path.is_file():
        with path.open("rb") as source:
            files[path.relative_to(sealed).as_posix()] = hashlib.file_digest(source, "sha256").hexdigest()
revision = subprocess.run(
    ["git", "-C", root, "rev-parse", "HEAD"], capture_output=True, text=True, check=False,
).stdout.strip()
(Path(out) / "provenance.json").write_text(json.dumps({
    "task": task, "harness": harness, "model": model, "version": version or None,
    "eda_threads": int(eda_threads),
    "budget": {
        "agent_seconds": int(os.environ["BENCH_AGENT_SECONDS"]) if os.environ.get("BENCH_AGENT_SECONDS")
        else tomllib.loads((sealed / "task.toml").read_text())["agent"]["timeout_sec"],
        "cpu_seconds": int(os.environ["BENCH_CPU_SECONDS"]) if os.environ.get("BENCH_CPU_SECONDS") else None,
        "checkpoint_seconds": 0 if install_only == "1" else int(os.environ.get("BENCH_CHECKPOINT_INTERVAL", "30")),
    },
    "install_only": install_only == "1",
    "opencode_snapshot": False if harness == "opencode" else None,
    "vm": {
        "acceleration": acceleration, "cpu_model": cpu_model,
        "ram_mib": os.environ.get("BENCH_RAM_MIB", "16384"),
        "vcpus": os.environ.get("BENCH_VCPUS", "4"),
    },
    "controller_revision": revision or None, "sealed_input_sha256": files,
}, indent=2) + "\n")
PROVENANCE
    qemu-img create -f qcow2 -F qcow2 -b "$base" "$disk"
fi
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
qemu-system-x86_64 -accel "$acceleration" -cpu "$cpu_model" -m "${BENCH_RAM_MIB:-16384}" \
    -smp "${BENCH_VCPUS:-4}" -display none -serial "file:$output/serial.log" \
    -drive "file=$disk,if=virtio,format=qcow2,discard=unmap" \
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
ssh "${options[@]}" -p "$port" "$guest" 'cloud-init status --wait'
if (( prepare )); then
    scp "${options[@]}" -P "$port" -r "$root/images" "$root/Makefile" "$root/scripts/environment-manifest.py" "$guest:"
    if (( prepare == 5 )); then
        docker save asic-agent-bench-lean:local | ssh "${options[@]}" -p "$port" "$guest" sudo docker load
    fi
    ssh "${options[@]}" -p "$port" "$guest" bash -s -- "$prepare" <<'PROVISION'
set -eu
if (( $1 < 3 )); then
    sudo fstrim -av
    sudo apt-get update
    sudo apt-get install -y docker.io docker-compose-v2 docker-buildx ca-certificates curl git make zstd
    sudo usermod -aG docker bench
    sudo systemctl enable --now docker
    curl -fsSL https://astral.sh/uv/install.sh | sh
    export PATH="$HOME/.local/bin:$PATH"
    sudo install -m 755 "$(command -v uv)" /usr/local/bin/uv
    sudo env UV_TOOL_DIR=/opt/bench-tools UV_TOOL_BIN_DIR=/usr/local/bin UV_PYTHON_INSTALL_DIR=/opt/bench-python make tools UV_TOOL_ARGS=--reinstall
    sudo make image
    sudo make physical-image
    sudo apt-get clean
fi
if [[ $1 == 5 ]]; then
    sudo bash images/preinstall.sh lean
else
    sudo make systemc-image
    if [[ $1 == 4 ]]; then
        sudo bash images/preinstall.sh systemc
    else
        if ! command -v zstd >/dev/null; then
            sudo apt-get update
            sudo apt-get install -y zstd
        fi
        sudo make lean-image
        sudo bash images/preinstall.sh
        sudo bash images/preinstall.sh lean
    fi
fi
# Catch incomplete upgrades before sealing a shared campaign base.
if [[ $1 != 4 ]]; then
    for family in rtl physical systemc lean; do
        sudo python3 environment-manifest.py "asic-agent-bench-$family:local"
    done
fi
sudo fstrim -av
sudo cloud-init clean --logs
sudo rm -f /home/bench/.ssh/authorized_keys
sudo poweroff
PROVISION
    wait "$pid"
    pid=
    chmod a-w "$disk"
    exit 0
fi
read -r _ task_image _ < "$scratch/task/environment/Dockerfile"
printf -v manifest_command 'python3 - %q' "$task_image"
if [[ $agent != oracle && ${BENCH_HARNESS_VERSION:-} =~ ^[0-9]+[.][0-9]+[.][0-9]+$ ]]; then
    printf -v manifest_command '%s --harness %q --version %q' "$manifest_command" "$agent" "$BENCH_HARNESS_VERSION"
fi
ssh "${options[@]}" -p "$port" "$guest" "$manifest_command" \
    < "$root/scripts/environment-manifest.py" > "$output/environment.json"
cached_image=$(python3 - "$output" "$scratch/task/environment/Dockerfile" <<'PYTHON'
import hashlib
import json
from pathlib import Path
import sys

out, dockerfile = map(Path, sys.argv[1:])
cached = json.loads((out / "environment.json").read_text()).get("harness_image")
if cached:
    # Preserve the common task fingerprint and record the rendered build input too.
    lines = dockerfile.read_text().splitlines(keepends=True)
    lines[0] = f"FROM {cached['name']}\n"
    dockerfile.write_text("".join(lines))
    path = out / "provenance.json"
    provenance = json.loads(path.read_text())
    provenance["rendered_dockerfile_sha256"] = hashlib.sha256(dockerfile.read_bytes()).hexdigest()
    provenance["harness_image"] = cached
    path.write_text(json.dumps(provenance, indent=2) + "\n")
    print(cached["name"])
PYTHON
)
if [[ -n $cached_image ]]; then echo "Using preinstalled $cached_image"; fi
scp "${options[@]}" -P "$port" -r "$scratch/task" "$guest:task"
# Copy only a dedicated benchmark credential file when supplied.
extra=()
if (( ! install_only )) && [[ -n ${BENCH_ENV_FILE:-} ]]; then
    scp "${options[@]}" -P "$port" "$BENCH_ENV_FILE" "$guest:bench.env"
    extra=(--env-file bench.env)
fi
model_args=()
version_args=()
timeout_args=()
if (( ! install_only )) && [[ -n $agent_seconds ]]; then
    multiplier=$(python3 - "$scratch/task/task.toml" "$agent_seconds" <<'TIMEOUT'
from pathlib import Path
import sys
import tomllib

task = tomllib.loads(Path(sys.argv[1]).read_text())
print(int(sys.argv[2]) / task["agent"]["timeout_sec"])
TIMEOUT
    )
    timeout_args=(--agent-timeout-multiplier "$multiplier")
fi
if [[ -n ${BENCH_HARNESS_VERSION:-} ]]; then version_args=(--agent-kwarg "version=$BENCH_HARNESS_VERSION"); fi
if [[ -n $cached_image ]]; then version_args+=(--agent-kwarg skip_install=true); fi
if [[ $agent != oracle ]]; then model_args=(-m "$model"); fi
if [[ $agent == opencode ]]; then
    # Keep controller checkpoints independent of OpenCode's Git snapshot subprocesses.
    model_args+=(--agent-env 'OPENCODE_CONFIG_CONTENT={"snapshot":false}')
fi
checkpoint_interval=${BENCH_CHECKPOINT_INTERVAL:-30}
artifact_args=(--artifact /workspace)
if (( install_only )); then
    artifact_args=(--install-only)
    checkpoint_interval=0
fi
if [[ ! $checkpoint_interval =~ ^(0|[1-9][0-9]*)$ ]]; then
    echo "BENCH_CHECKPOINT_INTERVAL must be a nonnegative integer" >&2
    exit 2
fi
printf -v command '%q ' bash -c 'echo $$ > "$HOME/harbor.pid"; exec "$@"' harbor-run harbor run -p task -e docker -a "$agent" "${model_args[@]}" "${timeout_args[@]}" \
    "${artifact_args[@]}" --agent-env "BENCH_EDA_THREADS=$eda_threads" "${version_args[@]}" "${extra[@]}"
if (( checkpoint_interval )); then
    scp "${options[@]}" -P "$port" "$root/scripts/capture.sh" "$guest:capture.sh"
    printf -v capture_command 'nohup bash capture.sh %q > capture.log 2>&1 < /dev/null & echo $! > capture.pid' "$checkpoint_interval"
    ssh "${options[@]}" -p "$port" "$guest" "$capture_command"
fi
start=$(date +%s)
cpu_start=$(awk '{print $14+$15}' "/proc/$pid/stat")
if [[ -n ${BENCH_CPU_SECONDS:-} ]]; then
    if [[ ! $BENCH_CPU_SECONDS =~ ^[1-9][0-9]*$ ]]; then
        echo "BENCH_CPU_SECONDS must be a positive integer" >&2
        exit 2
    fi
    (
        limit=$(( BENCH_CPU_SECONDS * $(getconf CLK_TCK) ))
        while kill -0 "$pid" 2>/dev/null; do
            current=$(awk '{print $14+$15}' "/proc/$pid/stat") || exit 0
            if (( current - cpu_start >= limit )); then
                printf '%s\n' "$((current - cpu_start))" > "$output/cpu-budget-reached"
                # Give Harbor a chance to tear down and write trial records.
                ssh "${options[@]}" -p "$port" "$guest" \
                    'if [ -s "$HOME/harbor.pid" ]; then kill -INT "$(cat "$HOME/harbor.pid")" 2>/dev/null || true; fi; ids=$(docker ps -q --filter label=com.docker.compose.service=main); if [ -n "$ids" ]; then docker stop -t 2 $ids; fi' \
                    >> "$output/qemu.log" 2>&1 || true
                exit 0
            fi
            sleep 1
        done
    ) &
    watchdog=$!
fi
set +e
ssh "${options[@]}" -p "$port" "$guest" "$command" > "$output/harbor.log" 2>&1
harbor_status=$?
status=$harbor_status
set -e
if [[ -n $watchdog ]]; then
    kill "$watchdog" 2>/dev/null || true
    wait "$watchdog" || true
    watchdog=
fi
cpu_end=$(awk '{print $14+$15}' "/proc/$pid/stat")
receive() {
    local entry=$1
    {
        ssh "${options[@]}" -p "$port" "$guest" tar -C . -cf - -- "$entry" \
            | python3 "$root/scripts/receive.py" "$output" "$entry"
    } 2>> "$output/transport.log"
}
receive jobs || status=1
if (( checkpoint_interval )); then
    ssh "${options[@]}" -p "$port" "$guest" 'kill "$(cat capture.pid)"' || true
    receive checkpoints || status=1
    scp "${options[@]}" -P "$port" "$guest:capture.log" "$output/capture.log" || true
fi
end=$(date +%s)
check_args=()
if (( install_only )); then check_args=(--install-only); fi
python3 "$root/scripts/trial-status.py" "$output" "$agent" \
    --version "${BENCH_HARNESS_VERSION:-}" "${check_args[@]}" || status=1
if (( ! install_only )) && [[ -n ${BENCH_GRADE_TESTS:-} ]]; then
    mapfile -t workspaces < <(find "$output/jobs" -type d -path '*/artifacts/workspace')
    if [[ ${#workspaces[@]} == 1 ]]; then
        python3 "$root/scripts/grade.py" "$task" "${workspaces[0]}" "$output/grade" \
            --tests "$BENCH_GRADE_TESTS" || status=1
    else
        echo "Expected one submitted workspace; found ${#workspaces[@]}" >&2
        status=1
    fi
fi
if [[ -f $output/cpu-budget-reached ]]; then status=124; fi
python3 - "$output" "$start" "$cpu_start" "$cpu_end" "$harbor_status" "$status" "$end" <<'PY'
import json
import os
from pathlib import Path
import sys

output, start, cpu_start, cpu_end, harbor_status, status, end = sys.argv[1:]
marker = Path(output) / "cpu-budget-reached"
ticks_at_stop = marker.read_text().strip() if marker.is_file() else ""
data = {
    "wall_seconds_including_export": int(end) - int(start),
    "qemu_cpu_seconds": (int(cpu_end) - int(cpu_start)) / os.sysconf("SC_CLK_TCK"),
    "harbor_exit_status": int(harbor_status),
    "runner_exit_status": int(status),
    "qemu_cpu_seconds_at_budget_signal": (
        int(ticks_at_stop) / os.sysconf("SC_CLK_TCK") if ticks_at_stop else None
    ),
}
(Path(output) / "run.json").write_text(json.dumps(data, indent=2) + "\n")
PY
python3 "$root/scripts/audit.py" "$output" || status=1
exit "$status"
