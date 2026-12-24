# TacFace - build, test and install from the command line.
#
#   make            debug build for the simulator
#   make run        build and run in the Connect IQ simulator (Ctrl-C to stop)
#   make run-demo   same, with fixed demo readings (for screenshots)
#   make test       run the unit tests in the simulator
#   make release    optimised build for the watch -> bin/release/TACFACE.PRG
#   make install    copy the release build to a watch mounted over USB
#   make help       list every target
#
# Needs the Connect IQ SDK (installed with Garmin's SDK Manager, together
# with the "Instinct 2X Solar" device) and a Java runtime.

CIQ_HOME := $(HOME)/Library/Application Support/Garmin/ConnectIQ
SDK      := $(shell cat "$(CIQ_HOME)/current-sdk.cfg" 2>/dev/null)
DEVICE   ?= instinct2x
KEY      ?= developer_key.der
WATCH    ?= /Volumes/GARMIN
JAVA     ?= java

MONKEYC   = $(JAVA) -Xms1g -Dfile.encoding=UTF-8 -Dapple.awt.UIElement=true \
            -jar "$(SDK)bin/monkeybrains.jar" -d $(DEVICE) -y $(KEY) -w -l 3
MONKEYDO  = $(JAVA) -classpath "$(SDK)bin/monkeybrains.jar" \
            com.garmin.monkeybrains.monkeydodeux.MonkeyDoDeux -d $(DEVICE) -s "$(SDK)bin/shell"

SOURCES := $(shell find source resources -type f) manifest.xml
APPS     = $(WATCH)/GARMIN/APPS

.DEFAULT_GOAL := build
.PHONY: build demo diag release test sim run run-demo install install-diag log fonts icon key clean help

help: ## list the targets
	@grep -E '^[a-z-]+:.*## ' $(MAKEFILE_LIST) | awk -F ':.*## ' '{printf "  %-13s %s\n", $$1, $$2}'

build: bin/tacface.prg ## debug build for the simulator

bin/tacface.prg: $(SOURCES) monkey.jungle $(KEY)
	$(MONKEYC) -f monkey.jungle -o $@

demo: bin/tacface_demo.prg ## build with fixed demo readings

bin/tacface_demo.prg: $(SOURCES) demo.jungle $(KEY)
	$(MONKEYC) -f demo.jungle -o $@

# The watch builds live in their own folders: on a case-insensitive disk
# bin/TACFACE.PRG would be the same file as the debug build bin/tacface.prg.
release: bin/release/TACFACE.PRG ## optimised build for the watch

bin/release/TACFACE.PRG: $(SOURCES) monkey.jungle $(KEY)
	$(MONKEYC) -f monkey.jungle -r -o $@

diag: bin/diag/TACFACE.PRG ## watch build that also writes a trace to the log

bin/diag/TACFACE.PRG: $(SOURCES) diag.jungle $(KEY)
	$(MONKEYC) -f diag.jungle -r -o $@

sim: ## start the Connect IQ simulator if it is not running
	@pgrep -f "ConnectIQ.app/Contents/MacOS/simulator" >/dev/null || \
	  { open -g "$(SDK)bin/ConnectIQ.app" && sleep 6; }

run: build sim ## build and run in the simulator
	$(MONKEYDO) -f bin/tacface.prg

run-demo: demo sim ## run the demo build in the simulator
	$(MONKEYDO) -f bin/tacface_demo.prg

test: sim ## run the unit tests in the simulator
	$(MONKEYC) -f monkey.jungle --unit-test -o bin/tacface_test.prg
	$(MONKEYDO) -f bin/tacface_test.prg -t | tee bin/test.log
	@grep -q '^PASSED' bin/test.log

install: release ## copy the release build to the watch
	@test -d "$(APPS)" || { echo "No watch at $(WATCH). Connect it over USB first."; exit 1; }
	cp bin/release/TACFACE.PRG "$(APPS)/TACFACE.PRG"
	@echo "Installed. Eject the watch, then pick TacFace under Watch Face."

install-diag: diag ## install the diagnostic build and enable its log
	@test -d "$(APPS)" || { echo "No watch at $(WATCH). Connect it over USB first."; exit 1; }
	cp bin/diag/TACFACE.PRG "$(APPS)/TACFACE.PRG"
	@# the trace stops after a fixed number of lines; clearing this face's
	@# own saved data re-arms it (the saved position is simply found again)
	rm -f "$(APPS)/DATA/TACFACE.DAT" "$(APPS)/DATA/TACFACE.IDX" "$(APPS)/DATA/TACFACE.IMT"
	touch "$(APPS)/LOGS/TACFACE.TXT"
	@echo "Installed. Wear it for a while, reconnect, then run: make log"

log: ## show the watch's log for this face and any crash report
	@for f in TACFACE.BAK TACFACE.TXT CIQ_LOG.YML; do \
	  if [ -s "$(APPS)/LOGS/$$f" ]; then echo "== $$f =="; cat "$(APPS)/LOGS/$$f"; fi; done

fonts: ## regenerate resources/fonts from assets/bdf
	python3 scripts/make_fonts.py

icon: ## regenerate the launcher icon
	python3 scripts/make_icon.py

key: $(KEY) ## create a signing key if there is none

$(KEY):
	openssl genrsa -out developer_key.pem 4096
	openssl pkcs8 -topk8 -inform PEM -outform DER -in developer_key.pem -out $@ -nocrypt

clean: ## remove build output
	rm -rf bin
