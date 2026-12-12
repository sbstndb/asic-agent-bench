HARBOR_COMMIT := 77a3a305cda7b78305caf605c9ef21a883695344
HARBOR ?= harbor

.PHONY: tools image smoke
tools:
	uv tool install $(UV_TOOL_ARGS) --python 3.13 'git+https://github.com/harbor-framework/harbor.git@$(HARBOR_COMMIT)'

image:
	docker build --platform linux/amd64 -f images/rtl.Dockerfile -t asic-agent-bench-rtl:local .

smoke:
	python3 scripts/smoke.py

.PHONY: physical-image
physical-image:
	docker build --platform linux/amd64 -f images/physical.Dockerfile -t asic-agent-bench-physical:local .

.PHONY: smoke-physical
smoke-physical:
	python3 scripts/smoke.py --physical

.PHONY: systemc-image smoke-systemc
systemc-image:
	docker build --platform linux/amd64 -t asic-agent-bench-systemc:local - < images/systemc.Dockerfile

smoke-systemc:
	python3 scripts/smoke.py --systemc

.PHONY: lean-image smoke-lean
lean-image:
	bash images/build-lean.sh

smoke-lean:
	python3 scripts/smoke.py --lean
