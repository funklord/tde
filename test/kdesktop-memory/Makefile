# make test                    the installed kdesktop, which fails before the fix
# make test BUILD=<dir>        the libtdeinit_kdesktop.so in that directory
.PHONY: test clean
test:
	timeout 150 ./harness.sh $(BUILD)

# out/ is this directory's own and holds nothing that is not made here.
clean:
	rm -rf ./out
