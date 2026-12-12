#!/usr/bin/env bash
# Runs inside the dedicated benchmark VM while Harbor is working.
set -euo pipefail
interval=${1:-30}
mkdir -p checkpoints
date +%s%N > checkpoints/started_ns
started=$SECONDS
cpu_start=$(awk '/^usage_usec/ {print $2}' /sys/fs/cgroup/cpu.stat)
previous=
mkdir -p checkpoints/proposals

collect_proposals() {
    local container=$1 name archive expected digest
    while IFS= read -r name; do
        if [[ ! $name =~ ^[0-9]+-[a-f0-9]{64}\.tar$ || -f checkpoints/proposals/$name ]]; then
            continue
        fi
        archive=$(mktemp checkpoints/.capture.XXXXXX)
        if docker exec "$container" cat "/workspace/.bench-submissions/$name" > "$archive"; then
            read -r digest _ < <(sha256sum "$archive")
            expected=${name%.tar}
            expected=${expected##*-}
            if [[ $digest == "$expected" ]]; then
                mv "$archive" "checkpoints/proposals/$name"
                local now usage
                now=$((SECONDS-started))
                usage=$(awk '/^usage_usec/ {print $2}' /sys/fs/cgroup/cpu.stat)
                printf '%s\t%s\t%s\n' "$now" "$((usage-cpu_start))" "${name%.tar}" \
                    >> checkpoints/proposals/observed.tsv
                docker exec "$container" head -c 256 "/workspace/.bench-submissions/${name%.tar}.label" \
                    > "checkpoints/proposals/${name%.tar}.label" || true
            fi
        fi
        if [[ -f $archive ]]; then rm -f -- "$archive"; fi
    done < <(docker exec "$container" find /workspace/.bench-submissions -maxdepth 1 \
        -type f -name '*.tar' -printf '%f\n' 2>/dev/null || true)
}

while true; do
    # The guest runs one Harbor task at a time.
    mapfile -t containers < <(docker ps -q --filter label=com.docker.compose.service=main)
    if [[ ${#containers[@]} == 1 ]]; then
        container=${containers[0]}
        collect_proposals "$container"
        archive=$(mktemp checkpoints/.capture.XXXXXX)
        if docker exec "$container" tar --sort=name --mtime=@0 --owner=0 --group=0 \
            --exclude=.git --exclude=.bench-submissions --exclude=logs --exclude=reports --exclude=results \
            --exclude=objects --exclude=build -C /workspace -cf - . > "$archive"; then
            read -r digest _ < <(sha256sum "$archive")
            if [[ $digest != "$previous" ]]; then
                stamp=$((SECONDS-started))
                cpu=$(awk '/^usage_usec/ {print $2}' /sys/fs/cgroup/cpu.stat)
                mv "$archive" "checkpoints/$stamp-$digest.tar"
                printf '%s\t%s\t%s\n' "$stamp" "$((cpu-cpu_start))" "$digest" >> checkpoints/captures.tsv
                previous=$digest
            fi
        fi
        if [[ -f $archive ]]; then rm -f "$archive"; fi
    fi
    sleep "$interval"
done
