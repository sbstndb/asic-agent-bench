"""Fingerprint the selected local benchmark image before a trial."""
import argparse
import json
import platform
import subprocess

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("image", help="Local Docker image used by the task")
args = parser.parse_args()


def command(*argv):
    try:
        return subprocess.check_output(argv, text=True, timeout=60).strip()
    except subprocess.CalledProcessError as error:
        raise SystemExit(f"{argv[0]} {argv[1]} failed during environment check (exit {error.returncode})") from None
    except subprocess.TimeoutExpired:
        raise SystemExit(f"{argv[0]} {argv[1]} timed out during environment check") from None


image = json.loads(command("docker", "image", "inspect", args.image))[0]
versions = command(
    "docker", "run", "--rm", "--pull", "never", "--network", "none",
    "--entrypoint", "bash", image["Id"], "-ec", r"""
set -o pipefail
export LC_ALL=C
version() {
    local tool=$1 line
    shift
    line=$("$@" 2>&1 | awk 'NF && !seen++ {print}')
    printf '%s\t%s\n' "$tool" "$line"
}
yosys_path=yosys
if [[ -n ${ORFS_FLOW:-} ]]; then yosys_path="$ORFS_FLOW/../tools/install/yosys/bin/yosys"; fi
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
printf '%s\n' 'module probe(input [3:0] a, b, output [3:0] y); assign y = a + b; endmodule' > "$work/probe.v"
yosys_log=$("$yosys_path" -Q -p "read_verilog $work/probe.v; synth -top probe; check -assert" 2>&1)
yosys_version=$(printf '%s\n' "$yosys_log" | awk '/^Yosys / {line=$0} END {print line}')
if [[ -z $yosys_version ]]; then
    echo "Yosys in the selected image did not report a version" >&2
    exit 1
fi
printf '%s\t%s\n' "yosys" "$yosys_version"
yosys_sha=$(sha256sum "$(command -v "$yosys_path")")
printf '%s\t%s\n' "yosys_executable_sha256" "${yosys_sha%% *}"
version iverilog iverilog -V
if command -v verilator >/dev/null; then version verilator verilator --version; fi
if [[ -n ${ORFS_FLOW:-} ]]; then
    version openroad "$ORFS_FLOW/../tools/install/OpenROAD/bin/openroad" -version
    cd "$ORFS_FLOW/platforms"
    for pdk in asap7 sky130hd sky130ram; do
        digest=$(find "$pdk" -type f -print0 | sort -z |
            xargs -0 -r sha256sum | sha256sum)
        printf '%s\t%s\n' "$pdk" "${digest%% *}"
    done
fi
""",
)
release = platform.freedesktop_os_release()
tools = dict(line.split("\t", 1) for line in versions.splitlines())
platform_digests = {
    name: tools.pop(name) for name in ("asap7", "sky130hd", "sky130ram") if name in tools
}
print(json.dumps({
    "system": {
        "os": release.get("PRETTY_NAME"),
        "kernel": platform.release(),
        "arch": platform.machine(),
    },
    "harbor": command("harbor", "--version"),
    "docker": command("docker", "version", "--format", "{{.Server.Version}}"),
    "image": {"name": args.image, "id": image["Id"]},
    "toolchain": {name: version.strip() or None for name, version in tools.items()},
    "platform_sha256": platform_digests,
}, indent=2))
