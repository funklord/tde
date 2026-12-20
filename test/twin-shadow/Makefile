# make test STOCK=<dir> FIXED=<dir>   the directories hold libtdeinit_twin.so
#                                     built without and with the fix; their
#                                     screenshots have to be the same
.PHONY: test clean
test:
	@[ -n "$(STOCK)" ] && [ -n "$(FIXED)" ] || { echo "name both: make test STOCK=<dir> FIXED=<dir>" >&2; exit 2; }
	timeout 120 ./harness.sh $(STOCK) out/stock
	timeout 120 ./harness.sh $(FIXED) out/fixed
	set -e; for s in open focused moved resized; do \
	    cmp out/stock/$$s.rgb out/fixed/$$s.rgb; done
	@echo "the same to the pixel"

# out/ is this directory's own and holds nothing that is not made here.
clean:
	rm -rf ./out
