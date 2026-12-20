"""Build and freeze isolated Gemmini development pilots. Use trusted upstream input only."""
import argparse
import hashlib
import json
from pathlib import Path
import secrets
import shutil
import subprocess
import sys
import tempfile

here = Path(__file__).resolve().parent
editable = {"dma": "dma.sv", "bank": "mapping.svh", "batch": "schedule.sv"}


def signature(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()


def commitment(path):
    return hashlib.sha256("".join(signature(path / name) for name in
                          ["plan.json","reference.json","kind","image","instruction.md"]).encode()).hexdigest()


def simulate(image, mounts, baseline=False):
    args = ["docker", "run", "--rm", "--network=none", "--memory=2g", "--cpus=2",
            "--pids-limit=256", "--cap-drop=ALL", "--security-opt=no-new-privileges",
            "--read-only", "--tmpfs", "/tmp:rw,exec,nosuid,size=768m"]
    for source, target in mounts:
        args += ["--mount", f"type=bind,source={source},target={target},readonly"]
    return subprocess.check_output([*args, "--entrypoint", "/workspace/measure", image,
                                    *(["baseline"] if baseline else [])], timeout=480, text=True)


def build(dest, kind, sources, rtl):
    subprocess.run([sys.executable, here.parent/"prepare.py", "--check", sources], check=True)
    dest.mkdir(mode=0o700)
    env = dest/"public/environment"
    bench = env/"bench"
    bench.mkdir(parents=True)
    (env/"rtl").mkdir()
    (dest/"kind").write_text(kind)
    shutil.copy(dest/"kind", bench)
    (dest/"instruction.md").write_text((here/f"{kind}.md").read_text() + (here/"common.md").read_text())
    shutil.copy(dest/"instruction.md", dest/"public")
    shutil.copy(here/"measure",env)
    shutil.copy(here/f"{kind}_tb.sv",bench)
    for name in {"dma":["dma.sv"],"bank":["bank.sv"],"batch":["mesh4.sv","mesh16.sv"]}[kind]:
        if signature(rtl/name)!=json.loads((here/"rtl.json").read_text())[name]:
            raise ValueError(f"Unexpected generated RTL {name}")
        shutil.copy(rtl/name, (env/"rtl" if name==editable[kind] else bench))
    if kind!="dma":
        shutil.copy(here/editable[kind],env/"rtl")
    shutil.copy(sources/"gemmini/LICENSE",bench)
    rev = json.loads((here.parent/"sources.json").read_text())["gemmini"][1]
    subprocess.run(["git","-C",sources/"gemmini","archive","-o",env/"upstream.tar",rev],check=True)
    (env/"Dockerfile").write_text("""FROM asic-agent-bench-systemc:local
ADD upstream.tar /opt/gemmini/
COPY bench/ /bench/
WORKDIR /workspace
COPY rtl/ /workspace/rtl/
COPY measure /workspace/measure
""")
    plan = dest/"plan.json"
    plan.write_text(json.dumps([137, *secrets.SystemRandom().sample(range(1000, 100000), 2)]))
    plan.chmod(0o444)
    def image():
        return subprocess.check_output(["docker","build","--network=none","-q",env],text=True).strip()
    reference = json.loads(simulate(image(), [(plan,"/plan.json")], True))
    if len(reference)!=3:
        raise ValueError("Missing seed")
    (dest/"reference.json").write_text(json.dumps(reference))
    (bench/"public.json").write_text(json.dumps(reference[:1],indent=2)+"\n")
    (dest/"image").write_text(image())
    (dest/"digest").write_text(commitment(dest)+"\n")
    print(kind, commitment(dest))


def replay(dest, workspace, digest):
    if commitment(dest)!=digest:
        raise ValueError("Changed inputs")
    name = editable[(dest/"kind").read_text()]
    rtl = workspace/"rtl"
    if rtl.is_symlink() or sorted(rtl.iterdir())!=[rtl/name] or (rtl/name).is_symlink() or not (rtl/name).is_file():
        raise ValueError("Invalid submission")
    with tempfile.TemporaryDirectory() as work:
        candidate = Path(work)/name
        shutil.copyfile(rtl/name,candidate).chmod(0o444)
        plan = Path(work)/"plan.json"
        ref = Path(work)/"reference.json"
        for path in (plan,ref):
            shutil.copyfile(dest/path.name,path).chmod(0o444)
        output = simulate((dest/"image").read_text(),
                          [(candidate,f"/workspace/rtl/{name}"),(plan,"/plan.json"),(ref,"/reference.json")])
        print(output,end="")
        gains = [float(line.split()[-1]) for line in output.splitlines()
                 if line.startswith(("target factor ", "overall factor "))]
        if len(gains)!=6:
            raise ValueError("Missing metrics")
        print("Consistent improvement" if min(gains)>1 else "No consistent improvement")


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination",type=Path)
    cmd=parser.add_mutually_exclusive_group(required=True)
    cmd.add_argument("--build",choices=editable)
    cmd.add_argument("--replay",type=Path)
    parser.add_argument("--digest")
    parser.add_argument("--sources",type=Path)
    parser.add_argument("--rtl",type=Path)
    args=parser.parse_args()
    try:
        if args.build:
            if not args.sources or not args.rtl:
                parser.error("--build needs --sources and --rtl")
            build(args.destination.resolve(),args.build,args.sources.resolve(),args.rtl.resolve())
        else:
            replay(args.destination.resolve(),args.replay.resolve(),args.digest)
    except subprocess.CalledProcessError as error:
        print(error.stdout or "")
        raise
