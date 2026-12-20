"""Freeze PULP workloads or replay a submitted source tree in a fresh container."""
import argparse
import hashlib
import json
from pathlib import Path
import secrets
import shutil
import subprocess
import tempfile


def commitment(directory):
    h = hashlib.sha256()
    for name in ("image", "plan.json", "reference.json"):
        h.update(hashlib.sha256((directory / name).read_bytes()).digest())
    return h.hexdigest()


def run(image, files, baseline=False):
    args = ["docker", "run", "--rm", "--network=none", "--memory=2g", "--cpus=2",
            "--pids-limit=256", "--cap-drop=ALL", "--security-opt=no-new-privileges",
            "--read-only", "--tmpfs", "/tmp:rw,exec,nosuid,size=1g"]
    for source, target in files:
        args += ["--mount", f"type=bind,source={source},target={target},readonly"]
    return subprocess.check_output([*args, "--entrypoint", "/workspace/measure", image,
                                    *(["baseline"] if baseline else [])], timeout=300, text=True)


def freeze(directory, image):
    directory.mkdir(mode=0o700)
    image_id = subprocess.check_output(["docker", "image", "inspect", "-f", "{{.Id}}", image],
                                       text=True).strip()
    (directory / "image").write_text(image_id)
    plan = [[137, 0]] + [[secrets.randbelow(999999)+1024, secrets.randbelow(8000)+1] for _ in range(2)]
    path = directory / "plan.json"
    path.write_text(json.dumps(plan))
    path.chmod(0o444)
    result = run(image_id, [(path, "/plan.json")], baseline=True)
    reference = json.loads(result)
    public = json.loads(Path(__file__).with_name("public.json").read_text())
    if len(reference) != len(plan) or reference[:1] != public or any(
            row.keys() != public[0].keys() for row in reference):
        raise ValueError("Reference drift or incomplete baseline")
    (directory / "reference.json").write_text(result)
    return commitment(directory)


def replay(directory, expected, workspace):
    if commitment(directory) != expected:
        raise ValueError("Frozen plan or image changed")
    source = workspace / "axi/src"
    if source.resolve() != source or any(not f.is_file() or f.is_symlink() for f in source.iterdir()):
        raise ValueError("Expected ordinary source files")
    image = (directory / "image").read_text().strip()
    with tempfile.TemporaryDirectory() as work:
        root = Path(work)
        for name in ("reference.json", "plan.json"):
            shutil.copyfile(directory / name, root / name).chmod(0o444)
        (root / "image").write_text(image)
        if commitment(root) != expected:
            raise ValueError("Changed inputs during staging")
        rtl = root / "rtl"
        rtl.mkdir()
        for f in source.iterdir():
            shutil.copyfile(f, rtl / f.name).chmod(0o444)
        rtl.chmod(0o755)
        result = run(image, [(root / "plan.json", "/plan.json"),
                             (root / "reference.json", "/reference.json"),
                             (rtl, "/workspace/axi/src")])
        print(result, end="")
        factors = [float(line.split()[-1]) for line in result.splitlines()
                   if line.startswith(("target factor ", "overall factor "))]
        if len(factors) != 6:
            raise ValueError("Missing summary")
        print("Improved on all three sets" if min(factors)>1 else "No consistent improvement")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("directory", type=Path)
    mode = parser.add_mutually_exclusive_group(required=True)
    mode.add_argument("--freeze", metavar="IMAGE")
    mode.add_argument("--replay", metavar="WORKSPACE", type=Path)
    parser.add_argument("--digest")
    args = parser.parse_args()
    try:
        if args.freeze:
            print(freeze(args.directory.resolve(), args.freeze))
        else:
            replay(args.directory.resolve(), args.digest, args.replay.resolve())
    except subprocess.CalledProcessError as e:
        print(e.stdout or "")
        raise
