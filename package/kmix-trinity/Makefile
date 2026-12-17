# `make deb` builds kmix-trinity from Trinity's own source package of the
# version below with our patches on top, into out/deb/. Their other packages
# only ask for kmix-trinity at a version or later, so it is rebuilt alone:
# debian/control is cut down to it and cmake builds nothing else.
#
# No root, and nothing is installed: what the build needs is unpacked into
# out/root and laid over /usr and /opt by test/kmix-mixers/in-root. The
# libraries it links and depends on are those installed here, so UPSTREAM is
# to be what this machine runs. The result is for debrepo; its name is ours.
UPSTREAM = 14.2.0~pre197-0debian13.0.0+10
VIBES    = 1
DATE     = Thu, 17 Dec 2026 20:00:00 +0100
SERIES   = feat-kmix-refresh feat-kmix-soft-mute fix-kmix-master-setting
PATCHES  = $(foreach s,$(SERIES),$(sort $(wildcard ../../patch/tdemultimedia/$(s)/*.patch)))
TREE     = out/src/tdemultimedia-trinity-14.2.0~pre197
VERSION  = 4:$(UPSTREAM)+vibes$(VIBES)
NEEDS    = cdbs tde-cdbs quilt tde-cmake tdelibs14-trinity tdelibs14-trinity-dev \
           libtqt3-mt libtqt3-mt-dev libtqt3-headers tqt3-dev-tools \
           libdbus-1-tqt libdbus-1-tqt-dev libdbus-1-dev
APT      = apt-get -o Dir::Etc::SourceList=$(CURDIR)/out/apt/sources.list \
           -o Dir::Etc::SourceParts=/dev/null -o Dir::State::Lists=$(CURDIR)/out/apt/lists \
           -o Dir::Cache=$(CURDIR)/out/apt/cache

.PHONY: deb clean

deb: out/root/opt/trinity/include
	[ -n "$(PATCHES)" ]
	mkdir -p out/apt/lists/partial out/apt/cache/archives/partial out/src out/deb
	echo 'deb-src http://trinitydesktop.mirrorservice.org/deb/trinity-testing excalibur main' \
	    > out/apt/sources.list
	[ -f out/src/tdemultimedia-trinity_$(UPSTREAM).dsc ] || { $(APT) update && \
	    cd out/src && $(APT) source --download-only tdemultimedia-trinity=4:$(UPSTREAM); }
	rm -rf ./$(TREE)
	cd out/src && dpkg-source -x tdemultimedia-trinity_$(UPSTREAM).dsc
	set -e; for p in $(PATCHES); do \
	    n=$$(basename $$(dirname $$p))-$$(basename $$p); \
	    patch -d $(TREE) -p1 --fuzz=0 -s < $$p; \
	    cp $$p $(TREE)/debian/patches/$$n; echo $$n >> $(TREE)/debian/patches/series; \
	done
	awk -v RS= -v ORS='\n\n' 'NR == 1 || /^Package: kmix-trinity\n/' $(TREE)/debian/control > out/control
	mv out/control $(TREE)/debian/control
	sed -i -e 's/-DBUILD_ALL="ON"/-DBUILD_KMIX="ON" -DBUILD_DOC="ON"/' \
	    -e 's/-DWITH_ALL_OPTIONS="ON"/-DWITH_ALSA="ON"/' -e '/^DEB_DH_STRIP_ARGS/d' \
	    -e '/^install\/tdemultimedia-kappfinder/,$$d' \
	    -e '2i DEB_DESTDIR = $$(CURDIR)/debian/tmp' $(TREE)/debian/rules
	{ printf 'tdemultimedia-trinity (%s) excalibur; urgency=low\n\n' '$(VERSION)'; \
	  printf '  * Only kmix-trinity, with the patches of ~/src/tde:\n'; \
	  sed -n 's/^Subject: \[PATCH[^]]*\] kmix: /    - /p' $(PATCHES); \
	  printf '\n -- Nabeel Sowan <nabeel@vibes.se>  %s\n\n' '$(DATE)'; \
	  cat $(TREE)/debian/changelog; } > out/changelog
	mv out/changelog $(TREE)/debian/changelog
	cd $(TREE) && ROOT=$(CURDIR)/out/root timeout 1800 $(CURDIR)/../../test/kmix-mixers/in-root \
	    env PATH=/opt/trinity/bin:$$PATH PKG_CONFIG_PATH=/opt/trinity/lib/pkgconfig \
	    DEB_BUILD_OPTIONS=parallel=12 QUILT_PATCHES=debian/patches \
	    dpkg-buildpackage -b -us -uc -d
	mv out/src/kmix-trinity*_*.deb out/deb/
	ls -l out/deb

out/root/opt/trinity/include:
	mkdir -p out/needs out/root
	cd out/needs && apt-get download $(NEEDS)
	for f in out/needs/*.deb; do dpkg-deb -x "$$f" out/root || exit 1; done

# out/ is this directory's own and holds nothing that is not made here.
clean:
	rm -rf ./out
