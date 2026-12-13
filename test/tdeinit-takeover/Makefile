# `make control` runs the installed TDE as it is. `make test` preloads
# startKdeinit() from TDELIBS, as checked out, into the program dcopserver
# rejects, so it fails on a stock clone and passes on the fix. Each first
# runs the cold case: with no session, kdialog must still start tdeinit. The shim
# build fetches the TQt headers into out/ (no root, nothing installed).
TDELIBS ?= ../../tdelibs
OUT      = out
GEN      = $(OUT)/gen
SRC      = $(TDELIBS)/tdecore/tdeapplication.cpp

.PHONY: test control clean FORCE

$(OUT)/root/usr/include/tqt3/tqstring.h:
		mkdir -p $(OUT)/deb
		cd $(OUT)/deb && apt-get download libtqt3-headers libtqt3-mt-dev
		dpkg-deb -x $(OUT)/deb/libtqt3-headers_*.deb $(OUT)/root
		dpkg-deb -x $(OUT)/deb/libtqt3-mt-dev_*.deb $(OUT)/root

# As the installed libtdecore was built: TDEHWLIB changes TDEInstance's
# layout, and without it the stock startKdeinit() corrupts the heap at
# its TDEInstance (2026-12-13, found by the stock shim crashing).
$(GEN)/tdemacros.h: $(TDELIBS)/tdecore/tdemacros.h.cmake
		mkdir -p $(GEN)
		sed -e 's/^#cmakedefine __TDE_HAVE_GCC_VISIBILITY.*/#define __TDE_HAVE_GCC_VISIBILITY 1/' \
		    -e 's/^#cmakedefine __TDE_HAVE_TDEHWLIB.*/#define __TDE_HAVE_TDEHWLIB 1/' \
		    -e 's/^#cmakedefine \([A-Z_]*\).*/#undef \1/' -e 's/@[A-Z_]*@//g' $< > $@

# my_system(), then everything between sessionSaving() and dcopFailure():
# startKdeinit() and any helper placed above it. Refuses an extract that
# lacks startKdeinit(), so a moved function fails here, not as a pass.
# Rebuilt every time: which branch the clone has out decides what is
# tested, and a switch can leave the file older than the shim.
$(GEN)/extract.cpp: FORCE
		mkdir -p $(GEN)
		sed -n '/^static int my_system/,/^}/p' $(SRC) > $@.tmp
		awk '/^bool TDEApplication::sessionSaving/ { s = 1; next } \
		     s == 1 && /^}/ { s = 2; next } \
		     /^void TDEApplication::dcopFailure/ { s = 0 } \
		     s == 2' $(SRC) >> $@.tmp
		grep -q '^void TDEApplication::startKdeinit()' $@.tmp
		grep -q '^static int my_system' $@.tmp
		mv $@.tmp $@

$(OUT)/shim.so: shim.cpp $(GEN)/extract.cpp $(GEN)/tdemacros.h $(OUT)/root/usr/include/tqt3/tqstring.h
		$(CXX) -Os -fPIC -shared -o $@ shim.cpp -I$(GEN) -I$(TDELIBS)/tdecore \
		    -I$(TDELIBS)/dcop -I$(OUT)/root/usr/include/tqt3 -DTQT_THREAD_SUPPORT \
		    /opt/trinity/lib/libtdecore.so.14 /opt/trinity/lib/libDCOP.so.14 \
		    $(firstword $(wildcard /usr/lib/*/libtqt-mt.so.3))

test: $(OUT)/shim.so
		@echo "TDELIBS $(TDELIBS): $$(git -C $(TDELIBS) rev-parse --abbrev-ref HEAD)"
		SHIM=$(CURDIR)/$(OUT)/shim.so COLD=1 timeout -k 10 120 ./harness.sh shim-cold
		SHIM=$(CURDIR)/$(OUT)/shim.so timeout -k 10 120 ./harness.sh shim

control:
		COLD=1 timeout -k 10 120 ./harness.sh installed-cold
		timeout -k 10 120 ./harness.sh installed

clean:
		rm -rf $(OUT)

FORCE:
