ZIRCON_PATH := $(abspath ../Zircon)
SVAROG_PATH := $(abspath ../Svarog)
IVERILOG_PATH := C:/msys64/ucrt64/bin

COMPILER := $(ZIRCON_PATH)/bin/zirconc.exe
INCLUDE := $(ZIRCON_PATH)/include
IVERILOG := $(IVERILOG_PATH)/iverilog.exe
VVP := $(IVERILOG_PATH)/vvp.exe

EXAMPLES := $(patsubst %.vel, %.sv, $(wildcard examples/*.vel))

default: build

bin/velesc.exe: $(wildcard src/*.zir)
	$(COMPILER) src/Main.zir -o $@ -I$(INCLUDE) -lDbgHelp

bin/veles.exe: $(wildcard tool/*.zir)
	$(COMPILER) tool/Main.zir -o $@ -I$(INCLUDE) -lDbgHelp -lucrt

examples/%.sv: examples/%.vel bin/velesc.exe
	bin/velesc.exe $< -o $@

tests/compare.out: examples/UartTx.sv examples/Alu.sv $(SVAROG_PATH)/uart_tx.sv $(SVAROG_PATH)/alu.sv tests/CompareTb.sv
	$(IVERILOG) -g2012 -o $@ $^

tests/Features.sv: tests/Features.vel bin/velesc.exe
	bin/velesc.exe $< -o $@

tests/features.out: tests/Features.sv tests/FeaturesTb.sv
	$(IVERILOG) -g2012 -o $@ $^

build: bin/velesc.exe bin/veles.exe

examples: $(EXAMPLES)

test: tests/compare.out
	$(VVP) -n $<

features: tests/features.out
	cd tests && $(VVP) -n features.out

clean:
	del /Q bin\*
