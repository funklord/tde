# `make test` builds kmix from TDEMULTIMEDIA, as checked out, and runs
# harness.sh on it: controls and cards that come and go, muting a control
# that has no switch, and keeping the chosen master. It fails on
# origin/master and passes on vibes/kmix, which has all the kmix branches. No real card is opened and nothing sounds; see
# fake_card.c and harness.sh. `make asan` is the same with kmix built for
# AddressSanitizer. Both fetch TDE's development packages into out/ (no
# root, nothing installed). real-card.sh, run on a test machine with
# out/user_control beside it, checks an installed kmix against the kernel.
TDEMULTIMEDIA ?= ../../tdemultimedia
OUT            = out
PACKAGES       = tde-cmake tdelibs14-trinity tdelibs14-trinity-dev \
                 libtqt3-mt libtqt3-mt-dev libtqt3-headers tqt3-dev-tools \
                 libdbus-1-tqt0 libdbus-1-tqt-dev libdbus-1-dev
IN_ROOT        = timeout 900 ./in-root env PATH=/opt/trinity/bin:$(PATH) \
                 PKG_CONFIG_PATH=/opt/trinity/lib/pkgconfig ASAN_OPTIONS=detect_leaks=0
CMAKE_ARGS     = -S $(TDEMULTIMEDIA) -DCMAKE_INSTALL_PREFIX=/opt/trinity \
                 -DBUILD_KMIX=ON -DWITH_ALSA=ON
SANITIZE       = -fsanitize=address

.PHONY: test asan root clean FORCE

root: $(OUT)/root/opt/trinity/include

$(OUT)/root/opt/trinity/include:
		mkdir -p $(OUT)/deb $(OUT)/root
		cd $(OUT)/deb && apt-get download $(PACKAGES)
		for f in $(OUT)/deb/*.deb; do dpkg-deb -x "$$f" $(OUT)/root || exit 1; done

$(OUT)/fake_card.so: fake_card.c
		mkdir -p $(OUT)
		$(CC) -Os -Wall -Wextra -fPIC -shared -DPIC -o $@ $< -lasound -ldl

$(OUT)/user_control: user_control.c
		mkdir -p $(OUT)
		$(CC) -Os -Wall -Wextra -o $@ $< -lasound

$(OUT)/applet_host: applet_host.cpp | root
		./in-root $(CXX) -Os -w -o $@ $< -I/opt/trinity/include -I/usr/include/tqt3 \
		    -DTQT_THREAD_SUPPORT -L/opt/trinity/lib -ltdeui -ltdecore -lDCOP -ltqt-mt -ldl

# Always through make: which branch the clone has out decides what is built.
$(OUT)/build/kmix/kmix: FORCE | root
		[ -f $(OUT)/build/Makefile ] || $(IN_ROOT) cmake -B $(OUT)/build $(CMAKE_ARGS)
		$(IN_ROOT) $(MAKE) -C $(OUT)/build/kmix

$(OUT)/asan/kmix/kmix: FORCE | root
		[ -f $(OUT)/asan/Makefile ] || $(IN_ROOT) cmake -B $(OUT)/asan $(CMAKE_ARGS) \
		    "-DCMAKE_CXX_FLAGS=-O1 -g -fno-omit-frame-pointer $(SANITIZE)" \
		    -DCMAKE_EXE_LINKER_FLAGS=$(SANITIZE) -DCMAKE_SHARED_LINKER_FLAGS=$(SANITIZE) \
		    -DCMAKE_MODULE_LINKER_FLAGS=$(SANITIZE)
		$(IN_ROOT) $(MAKE) -C $(OUT)/asan/kmix

test: $(OUT)/fake_card.so $(OUT)/applet_host $(OUT)/build/kmix/kmix
		@echo "TDEMULTIMEDIA $(TDEMULTIMEDIA): $$(git -C $(TDEMULTIMEDIA) rev-parse --abbrev-ref HEAD)"
		LIMIT=600 ./harness.sh $(OUT)/build/kmix

asan: $(OUT)/fake_card.so $(OUT)/applet_host $(OUT)/asan/kmix/kmix
		LIMIT=600 ASAN_OPTIONS=detect_leaks=0 SANITIZER=$$($(CC) -print-file-name=libasan.so) \
		    ./harness.sh $(OUT)/asan/kmix

# out/ is this directory's own and holds nothing that is not made here.
clean:
		rm -rf ./out
