# `make test` builds lisa and reslisa from TDENETWORK, as checked out, and
# starts each with its stdout on a pipe. It passes when the pipe closes once
# the daemon is running, so it fails on a stock clone and passes on
# fix/lisa-detach-stdio. Both run in a user, network and PID namespace of
# their own: root there opens the raw socket lisa wants, nothing is
# installed, and the daemon dies with the namespace's shell.
TDENETWORK ?= ../../tdenetwork
SRC         = $(TDENETWORK)/lanbrowsing/lisa
OUT         = out
LIB         = addressvalidator.cpp netmanager.cpp netscanner.cpp \
              ipaddress.cpp mystring.cpp client.cpp configfile.cpp
LIBSRC      = $(addprefix $(SRC)/,$(LIB))

.PHONY: test clean FORCE

# What the CMake build's config.h gives these sources on Linux.
$(OUT)/config.h:
		mkdir -p $(OUT)
		printf '#define HAVE_UNISTD_H 1\n#define HAVE_SYS_SELECT_H 1\n' > $@

# Only loopback: the probe asks nothing of the network.
$(OUT)/lisarc:
		mkdir -p $(OUT)
		printf '%s\n' 'PingAddresses = 127.0.0.1/255.255.255.255;' \
		    'AllowedAddresses = 127.0.0.1/255.255.255.255' \
		    'BroadcastNetwork = 127.0.0.1/255.255.255.255' \
		    'SearchUsingNmblookup = 0' > $@

# Rebuilt every time: which branch the clone has out decides what is
# tested, and a switch can leave the sources older than the binaries.
$(OUT)/lisa: $(OUT)/config.h FORCE
		g++ -O1 -w -I$(OUT) -o $@ $(SRC)/main.cpp $(LIBSRC)

$(OUT)/reslisa: $(OUT)/config.h FORCE
		g++ -O1 -w -I$(OUT) -o $@ $(SRC)/strictmain.cpp $(LIBSRC)

# lisa reads its config after chdir("/"), so the path is absolute. `cat`
# gets 8 s: stock lisa holds the pipe until the namespace ends, and that
# is the failure.
test: $(OUT)/lisa $(OUT)/reslisa $(OUT)/lisarc
		@for d in lisa reslisa; do \
			timeout 30 unshare -rnp --fork sh -c \
			    'ip link set lo up; \
			     ./$(OUT)/'$$d' -q -c $(CURDIR)/$(OUT)/lisarc | timeout 8 cat; \
			     rc=$$?; p=$$(pidof '$$d'); \
			     [ -n "$$p" ] || { echo "'$$d': not running"; exit 1; }; \
			     [ $$rc = 0 ] || { echo "'$$d': still holds the pipe ($$(readlink /proc/$$p/fd/1))"; exit 1; }; \
			     echo "'$$d': let go of the pipe ($$(readlink /proc/$$p/fd/1))"' \
			    || exit 1; \
		done

clean:
		rm -f $(OUT)/lisa $(OUT)/reslisa $(OUT)/config.h $(OUT)/lisarc
		rmdir $(OUT) 2>/dev/null || true
