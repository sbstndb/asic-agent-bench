"""Build and freeze isolated Gemmini development pilots. Use trusted upstream input only."""
import argparse
import hashlib
import json
from pathlib import Path
import secrets
import scoring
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
                          ["plan.json","reference.json","kind","image","instruction.md",
                           "public/environment/bench/scoring.py"]).encode()).hexdigest()


def simulate(image, mounts, baseline=False):
    args = ["docker", "run", "--rm", "--network=none", "--memory=2g", "--cpus=2",
            "--pids-limit=256", "--cap-drop=ALL", "--security-opt=no-new-privileges",
            "--read-only", "--tmpfs", "/tmp:rw,exec,nosuid,size=768m"]
    for source, target in mounts:
        args += ["--mount", f"type=bind,source={source},target={target},readonly"]
    return subprocess.check_output([*args, "--entrypoint", "/workspace/measure", image,
                                    *(["baseline"] if baseline else [])], timeout=480, text=True)


def create_plan(path):
    # Draw once per campaign. Sample all nine phases of the bank stall pattern.
    rng = secrets.SystemRandom()
    phases = list(range(9))
    rng.shuffle(phases)
    seeds = []
    for index, phase in enumerate(phases):
        seeds.extend(rng.sample(range(1008+phase,100000,9), 3 if index<2 else 2))
    rng.shuffle(seeds)
    with path.open("x") as out:
        path.chmod(0o600)
        json.dump(scoring.validate_plan([scoring.PUBLIC, *seeds]),out)
    print("Plan commitment",signature(path))


def build(dest, kind, sources, rtl, shared):
    plan_bytes = shared.read_bytes()
    scoring.validate_plan(json.loads(plan_bytes))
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
    shutil.copy(here/"scoring.py",bench)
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
    plan.write_bytes(plan_bytes)
    plan.chmod(0o444)
    def image():
        return subprocess.check_output(["docker","build","--network=none","-q",env],text=True).strip()
    reference = json.loads(simulate(image(), [(plan,"/plan.json")], True))
    if len(reference)!=scoring.PRIVATE+1:
        raise ValueError("Missing seed")
    (dest/"reference.json").write_text(json.dumps(reference))
    (bench/"public.json").write_text(json.dumps(reference[:1],indent=2)+"\n")
    (dest/"image").write_text(image())
    (dest/"digest").write_text(commitment(dest)+"\n")
    print(kind, commitment(dest), "plan", signature(plan))


def replay(dest, workspace, digest, evidence=None):
    if commitment(dest)!=digest:
        raise ValueError("Changed inputs")
    if signature(dest/"public/environment/bench/scoring.py") != signature(here/"scoring.py"):
        raise ValueError("Restore the scoring version used to freeze this pilot")
    name = editable[(dest/"kind").read_text()]
    rtl = workspace/"rtl"
    if rtl.is_symlink() or sorted(rtl.iterdir())!=[rtl/name] or (rtl/name).is_symlink() or not (rtl/name).is_file():
        raise ValueError("Invalid submission")
    with tempfile.TemporaryDirectory() as work:
        candidate = Path(work)/name
        shutil.copyfile(rtl/name,candidate).chmod(0o444)
        plan = Path(work)/"plan.json"
        shutil.copyfile(dest/"plan.json",plan).chmod(0o444)
        scoring.validate_plan(json.loads(plan.read_text()))
        kind = (dest/"kind").read_text()
        refs = json.loads((dest/"reference.json").read_text())
        output = simulate((dest/"image").read_text(),
                          [(candidate,f"/workspace/rtl/{name}"),(plan,"/plan.json")], True)
        rows = json.loads(output)
        if evidence is not None:
            # Store paired raw measurements outside the submitted workspace.
            if evidence.resolve().is_relative_to(workspace.resolve()):
                raise ValueError("Evidence must stay outside the workspace")
            with evidence.open("x") as stream:
                evidence.chmod(0o600)
                json.dump(dict(task=kind, commitment=digest, plan_sha256=signature(plan),
                               candidate_sha256=signature(candidate), reference=refs,
                               candidate=rows), stream)
        print("Public diagnostic")
        public_ok,_ = scoring.compare(kind, refs[:1], rows[:1])
        print("Private paired profiles", scoring.PRIVATE)
        good, improved = scoring.compare(kind, refs[1:], rows[1:])
        if not (good and public_ok):
            raise SystemExit("Regression")
        print("Consistent improvement" if improved else "No consistent improvement")


if __name__=="__main__":
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("destination",type=Path)
    cmd=parser.add_mutually_exclusive_group(required=True)
    cmd.add_argument("--init-plan",action="store_true")
    parser.add_argument("--plan",type=Path)
    cmd.add_argument("--build",choices=editable)
    cmd.add_argument("--replay",type=Path)
    parser.add_argument("--digest")
    parser.add_argument("--evidence",type=Path,help="New controller-only JSON for paired measurements")
    parser.add_argument("--sources",type=Path)
    parser.add_argument("--rtl",type=Path)
    args=parser.parse_args()
    try:
        if args.init_plan:
            create_plan(args.destination)
        elif args.build:
            if not args.plan:
                parser.error("--build needs the shared --plan")
            if not args.sources or not args.rtl:
                parser.error("--build needs --sources and --rtl")
            build(args.destination.resolve(),args.build,args.sources.resolve(),args.rtl.resolve(),args.plan.resolve())
        else:
            replay(args.destination.resolve(),args.replay.resolve(),args.digest,args.evidence)
    except subprocess.CalledProcessError as error:
        print(error.stdout or "")
        raise
