# Builds chosen binary packages of a Trinity source package with our patches.
# The Makefile that includes this sets:
#   SOURCE, UPSTREAM          Trinity's source package and its version
#   BINARY                    the package or packages to build from it; one
#                             that others need at an exact version takes
#                             those others with it
#   VIBES, DATE               our revision of it, and when it was raised
#   PATCHES                   the patches, in order
#   RULES                     sed expressions for debian/rules, if any
#   NEW_FILES                 package:/path of each file a patch adds. Trinity's
#                             packages list their files, so one that is not
#                             named is left out, and nothing says so
#   ALL_NEEDS                set where the few packages in NEEDS will not do:
#                             all that apt names for the source is unpacked
#
#   WHOLE                     set where the rules only work with every package
#                             of the source; BINARY are still all that is kept
#   LIMIT                     seconds the build may take, 10800 unless set
#
# `make resume` goes on with a build that was cut short, from the objects it
# left; `make deb` starts over.
#
# No root, and nothing is installed: what the build needs is unpacked into
# out/root and laid over /usr and /opt by test/kmix-mixers/in-root. The
# libraries it links and depends on are those installed here, so UPSTREAM is
# to be what this machine runs. The result is for debrepo; its name is ours.
EMPTY    =
SPACE    = $(EMPTY) $(EMPTY)
TREE     = out/src/$(SOURCE)-$(firstword $(subst -, ,$(UPSTREAM)))
VERSION  = 4:$(UPSTREAM)+vibes$(VIBES)
NEEDS    = cdbs tde-cdbs quilt tde-cmake tdelibs14-trinity tdelibs14-trinity-dev \
           libtqt3-mt libtqt3-mt-dev libtqt3-headers tqt3-dev-tools \
           libdbus-1-tqt0 libdbus-1-tqt-dev libdbus-1-dev
APT      = apt-get -o Dir::Etc::SourceList=$(CURDIR)/out/apt/sources.list \
           -o Dir::Etc::SourceParts=/dev/null -o Dir::State::Lists=$(CURDIR)/out/apt/lists \
           -o Dir::Cache=$(CURDIR)/out/apt/cache

LIMIT   ?= 10800
BUILD    = cd $(TREE) && ROOT=$(CURDIR)/out/root timeout $(LIMIT) $(CURDIR)/../../test/kmix-mixers/in-root \
           env PATH=/opt/trinity/bin:$$PATH PKG_CONFIG_PATH=/opt/trinity/lib/pkgconfig \
           DEB_BUILD_OPTIONS=parallel=12 QUILT_PATCHES=debian/patches \
           dpkg-buildpackage -b -us -uc -d

# Not /tmp: a compile of this size needs room, and /tmp is everybody's.
export TMPDIR = $(CURDIR)/out/tmp
$(shell mkdir -p out/tmp)

.PHONY: deb resume collect compare clean

deb: out/root/opt/trinity/include
	[ -n "$(PATCHES)" ]
	mkdir -p out/apt/lists/partial out/apt/cache/archives/partial out/src out/deb
	echo 'deb-src http://trinitydesktop.mirrorservice.org/deb/trinity-testing excalibur main' \
	    > out/apt/sources.list
	[ -f out/src/$(SOURCE)_$(UPSTREAM).dsc ] || { $(APT) update && \
	    cd out/src && $(APT) source --download-only $(SOURCE)=4:$(UPSTREAM); }
# What apt would install to build the source; -s only asks it.
	[ -z "$(ALL_NEEDS)" ] || [ -f out/more/done ] || { set -e; mkdir -p out/more; \
	    apt-get -s --no-install-recommends build-dep ./out/src/$(SOURCE)_$(UPSTREAM).dsc \
	        | sed -n 's/^Inst \([^ ]*\).*/\1/p' > out/more/list; \
	    [ -s out/more/list ]; (cd out/more && apt-get download $$(cat list)); \
	    for f in out/more/*.deb; do dpkg-deb -x "$$f" out/root || exit 1; done; \
	    touch out/more/done; }
	rm -rf ./$(TREE)
	cd out/src && dpkg-source -x $(SOURCE)_$(UPSTREAM).dsc
	set -e; for p in $(PATCHES); do \
	    n=$$(basename $$(dirname $$p))-$$(basename $$p); \
	    patch -d $(TREE) -p1 --fuzz=0 -s < $$p; \
	    cp $$p $(TREE)/debian/patches/$$n; echo $$n >> $(TREE)/debian/patches/series; \
	done
	[ -n "$(WHOLE)" ] || { awk -v RS= -v ORS='\n\n' 'NR == 1 || /^Package: ($(subst $(SPACE),|,$(strip $(BINARY))))\n/' $(TREE)/debian/control > out/control \
	    && mv out/control $(TREE)/debian/control; }
	sed -i -e '' $(RULES) $(TREE)/debian/rules
	set -e; for f in $(NEW_FILES); do \
	    echo "debian/tmp$${f#*:}" >> $(TREE)/debian/$${f%%:*}.install; done
	{ printf '$(SOURCE) (%s) excalibur; urgency=low\n\n' '$(VERSION)'; \
	  printf '  * Only $(BINARY), with the patches of ~/src/tde:\n'; \
	  sed -n 's/^Subject: \[PATCH[^]]*\] /    - /p' $(PATCHES); \
	  printf '\n -- Nabeel Sowan <nabeel@vibes.se>  %s\n\n' '$(DATE)'; \
	  cat $(TREE)/debian/changelog; } > out/changelog
	mv out/changelog $(TREE)/debian/changelog
	$(BUILD)
	$(MAKE) collect

resume:
	$(BUILD) -nc
	$(MAKE) collect

collect:
	for b in $(BINARY); do mv out/src/$${b}_*.deb out/deb/ || exit 1; \
	    for d in out/src/$$b-dbgsym_*.deb; do [ ! -f "$$d" ] || mv "$$d" out/deb/; done; done
	$(MAKE) compare

# A package can come out all but empty and the build still succeed, as one did
# here, so every file in Trinity's has to be in ours too.
compare:
	mkdir -p out/theirs
	cd out/theirs && for b in $(BINARY); do ls $${b}_*$(UPSTREAM)_*.deb > /dev/null 2>&1 \
	    || apt-get download $$b=4:$(UPSTREAM) || exit 1; done
	set -e; for b in $(BINARY); do \
	    dpkg-deb -c out/theirs/$${b}_*$(UPSTREAM)_*.deb | awk -v b=$$b '{print b, $$6}'; done | sort > out/files.theirs
	set -e; for b in $(BINARY); do \
	    dpkg-deb -c out/deb/$${b}_$(UPSTREAM)+vibes$(VIBES)_*.deb | awk -v b=$$b '{print b, $$6}'; done | sort > out/files.ours
	set -e; for b in $(BINARY); do grep -q "^$$b " out/files.theirs; done
	set -e; for f in $(NEW_FILES); do grep -qx "$${f%%:*} \.$${f#*:}" out/files.ours; done
	@if comm -23 out/files.theirs out/files.ours | grep .; then \
	    echo "these files of Trinity's are missing from our package" >&2; exit 1; fi
	ls -l out/deb

out/root/opt/trinity/include:
	mkdir -p out/needs out/root
	cd out/needs && apt-get download $(NEEDS)
	for f in out/needs/*.deb; do dpkg-deb -x "$$f" out/root || exit 1; done

# out/ is this directory's own and holds nothing that is not made here.
clean:
	rm -rf ./out
