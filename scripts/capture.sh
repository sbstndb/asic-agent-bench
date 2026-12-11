#!/usr/bin/env bash
# Runs inside the dedicated benchmark VM while Harbor is working.
set -euo pipefail
interval=${1:-30}
mkdir -p checkpoints
started=$SECONDS
cpu_start=$(awk '/^usage_usec/ {print $2}' /sys/fs/cgroup/cpu.stat)
previous=
while true; do
    # The guest runs one Harbor task at a time.
    mapfile -t containers < <(docker ps -q --filter label=com.docker.compose.service=main)
    if [[ ${#containers[@]} == 1 ]]; then
        container=${containers[0]}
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
