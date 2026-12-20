# make test                    the installed kicker, which fails before the fix
# make test BUILD=<kicker's build directory>   the taskbar built there
.PHONY: test clean
test:
	mkdir -p out
	timeout 150 ./harness.sh $(if $(BUILD),$(BUILD)/taskmanager $(BUILD)/taskbar) 2> out/stderr

# out/ is this directory's own and holds nothing that is not made here.
clean:
	rm -rf ./out
