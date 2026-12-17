# Builds one binary package of a Trinity source package with our patches.
# The Makefile that includes this sets:
#   SOURCE, BINARY, UPSTREAM  Trinity's source, the package, its version
#   VIBES, DATE               our revision of it, and when it was raised
#   PATCHES                   the patches, in order
#   RULES                     sed expressions for debian/rules, if any
#   NEEDS_ALSO                further packages the build unpacks, if any
#
# No root, and nothing is installed: what the build needs is unpacked into
# out/root and laid over /usr and /opt by test/kmix-mixers/in-root. The
# libraries it links and depends on are those installed here, so UPSTREAM is
# to be what this machine runs. The result is for debrepo; its name is ours.
TREE     = out/src/$(SOURCE)-$(firstword $(subst -, ,$(UPSTREAM)))
VERSION  = 4:$(UPSTREAM)+vibes$(VIBES)
NEEDS    = cdbs tde-cdbs quilt tde-cmake tdelibs14-trinity tdelibs14-trinity-dev \
           libtqt3-mt libtqt3-mt-dev libtqt3-headers tqt3-dev-tools \
           libdbus-1-tqt0 libdbus-1-tqt-dev libdbus-1-dev $(NEEDS_ALSO)
APT      = apt-get -o Dir::Etc::SourceList=$(CURDIR)/out/apt/sources.list \
           -o Dir::Etc::SourceParts=/dev/null -o Dir::State::Lists=$(CURDIR)/out/apt/lists \
           -o Dir::Cache=$(CURDIR)/out/apt/cache

.PHONY: deb clean

deb: out/root/opt/trinity/include
	[ -n "$(PATCHES)" ]
	mkdir -p out/apt/lists/partial out/apt/cache/archives/partial out/src out/deb
	echo 'deb-src http://trinitydesktop.mirrorservice.org/deb/trinity-testing excalibur main' \
	    > out/apt/sources.list
	[ -f out/src/$(SOURCE)_$(UPSTREAM).dsc ] || { $(APT) update && \
	    cd out/src && $(APT) source --download-only $(SOURCE)=4:$(UPSTREAM); }
	rm -rf ./$(TREE)
	cd out/src && dpkg-source -x $(SOURCE)_$(UPSTREAM).dsc
	set -e; for p in $(PATCHES); do \
	    n=$$(basename $$(dirname $$p))-$$(basename $$p); \
	    patch -d $(TREE) -p1 --fuzz=0 -s < $$p; \
	    cp $$p $(TREE)/debian/patches/$$n; echo $$n >> $(TREE)/debian/patches/series; \
	done
	awk -v RS= -v ORS='\n\n' 'NR == 1 || /^Package: $(BINARY)\n/' $(TREE)/debian/control > out/control
	mv out/control $(TREE)/debian/control
	sed -i -e '' $(RULES) $(TREE)/debian/rules
	{ printf '$(SOURCE) (%s) excalibur; urgency=low\n\n' '$(VERSION)'; \
	  printf '  * Only $(BINARY), with the patches of ~/src/tde:\n'; \
	  sed -n 's/^Subject: \[PATCH[^]]*\] /    - /p' $(PATCHES); \
	  printf '\n -- Nabeel Sowan <nabeel@vibes.se>  %s\n\n' '$(DATE)'; \
	  cat $(TREE)/debian/changelog; } > out/changelog
	mv out/changelog $(TREE)/debian/changelog
	cd $(TREE) && ROOT=$(CURDIR)/out/root timeout 1800 $(CURDIR)/../../test/kmix-mixers/in-root \
	    env PATH=/opt/trinity/bin:$$PATH PKG_CONFIG_PATH=/opt/trinity/lib/pkgconfig \
	    DEB_BUILD_OPTIONS=parallel=12 QUILT_PATCHES=debian/patches \
	    dpkg-buildpackage -b -us -uc -d
	mv out/src/$(BINARY)*_*.deb out/deb/
# A package can come out all but empty and the build still succeed, as one did
# here, so every file in Trinity's has to be in ours too.
	mkdir -p out/theirs
	[ -f out/theirs/done ] || { cd out/theirs && \
	    apt-get download $(BINARY)=4:$(UPSTREAM) && touch done; }
	dpkg-deb -c out/theirs/$(BINARY)_*.deb | awk '{print $$6}' | sort > out/files.theirs
	dpkg-deb -c out/deb/$(BINARY)_$(UPSTREAM)+vibes$(VIBES)_*.deb | awk '{print $$6}' | sort > out/files.ours
	[ -s out/files.theirs ]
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
