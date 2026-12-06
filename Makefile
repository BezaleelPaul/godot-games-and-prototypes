SHELL := /bin/bash
PROJECT ?= abyssal_frontier
MODE ?= compatibility

.PHONY: verify verify-json import test renderer sprite help

help:
	@echo "make verify            import + all headless test suites"
	@echo "make verify-json       same, machine-readable"
	@echo "make import            reimport assets only"
	@echo "make renderer MODE=mobile   switch renderer (compatibility|mobile|forward_plus)"
	@echo "make sprite            re-render every creature turntable sheet"
	@echo "make audio             re-synthesise impact/atmosphere SFX"
	@echo "make sprite-one CREATURE=jelly   re-render one creature"

verify:
	./tools/verify.sh --project $(PROJECT)

verify-json:
	./tools/verify.sh --project $(PROJECT) --json

import:
	godot --headless --path $(PROJECT) --import

test: verify

renderer:
	./tools/set_renderer.sh $(MODE) $(PROJECT)

# Regenerates every creature atlas from Blender, then verifies.
sprite:
	./tools/doomgen/build.sh
	./tools/verify.sh

sprite-one:
	CREATURE=$(CREATURE) ./tools/doomgen/build.sh
	./tools/verify.sh

audio:
	python3 tools/audio/build_sfx.py
	./tools/verify.sh
