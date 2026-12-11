from pathlib import Path
import sys

raise SystemExit(0 if (Path(sys.argv[1]) / "metadata.json").exists() else 1)
