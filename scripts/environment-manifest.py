"""Fingerprint the selected local benchmark image before a trial."""
import argparse
import json
import platform
import re
import subprocess

parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("image", help="Local Docker image used by the task")
parser.add_argument("--harness", choices=["claude-code", "codex", "pi", "opencode"])
parser.add_argument("--version")
args = parser.parse_args()


def command(*argv):
    try:
        return subprocess.check_output(argv, text=True, timeout=60).strip()
    except subprocess.CalledProcessError as error:
        raise SystemExit(f"{argv[0]} {argv[1]} failed during environment check (exit {error.returncode})") from None
    except subprocess.TimeoutExpired:
        raise SystemExit(f"{argv[0]} {argv[1]} timed out during environment check") from None


image = json.loads(command("docker", "image", "inspect", args.image))[0]
# Keep the common EDA image as the comparison baseline across harnesses.
harness_image = None
if args.harness and args.version:
    tag = f"{args.image.removesuffix(':local')}:{args.harness}-{args.version}"
    if command("docker", "image", "ls", "-q", tag):
        cached = json.loads(command("docker", "image", "inspect", tag))[0]
        layers = image["RootFS"]["Layers"]
        if cached["RootFS"]["Layers"][:len(layers)] != layers:
            raise SystemExit(f"stale EDA layers in {tag}, rebuild the harness images")
        cli = "claude" if args.harness == "claude-code" else args.harness
        detected = command("docker", "run", "--rm", "--network", "none", "--pull", "never",
                           "--entrypoint", cli, cached["Id"], "--version")
        if args.version not in re.findall(r"(?<![\w.])\d+\.\d+\.\d+(?![\w.+-])", detected):
            raise SystemExit(f"unexpected harness version for {tag}: {detected}")
        harness_image = {"name": tag, "id": cached["Id"], "version": args.version}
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
if command -v lean >/dev/null; then version lean lean --version; fi
if [[ -f /usr/include/systemc ]]; then
    version systemc dpkg-query -W libsystemc-dev
    version g++ g++ --version
fi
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
    "harness_image": harness_image,
    "toolchain": {name: version.strip() or None for name, version in tools.items()},
    "platform_sha256": platform_digests,
}, indent=2))
