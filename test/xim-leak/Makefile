# make test          the installed TQt, which fails before the fix
# make test-plugin   the plugin as ../../tqt has it checked out
#
# TQt's headers are the ones package/tdebase-trinity unpacked, laid over /usr
# in a mount namespace; run `make deb` there once, or name another ROOT.
TQT     = $(CURDIR)/../../tqt
ROOT   ?= $(CURDIR)/../../package/tdebase-trinity/out/root
IN_ROOT = ROOT=$(ROOT) timeout 300 ../kmix-mixers/in-root
XIM     = $(TQT)/plugins/src/inputmethods/xim
FLAGS   = -w -O1 -DTQT_THREAD_SUPPORT -D_REENTRANT -I/usr/include/tqt3

.PHONY: test test-plugin clean FORCE

out/dialogs: dialogs.cpp
	mkdir -p out
	$(IN_ROOT) g++ $(FLAGS) -o $@ $< -ltqt-mt -lX11

# Always built: which branch the clone has out decides what it is.
out/libqxim.so: FORCE
	mkdir -p out
	$(IN_ROOT) tqmoc $(XIM)/qximinputcontext.h -o out/moc_context.cpp
	$(IN_ROOT) tqmoc $(XIM)/qximinputcontextplugin.h -o out/moc_plugin.cpp
	$(IN_ROOT) g++ $(FLAGS) -fPIC -shared -DTQT_PLUGIN -DTQT_SHARED \
	    -DTQT_NO_XINERAMA -I/usr/include/freetype2 \
	    -I/usr/include/tqt3/private -I$(XIM) -I$(TQT)/mkspecs/linux-g++ \
	    -I$(TQT)/src/kernel -o $@ $(XIM)/qximinputcontext_x11.cpp \
	    $(XIM)/qximinputcontextplugin.cpp out/moc_context.cpp \
	    out/moc_plugin.cpp -ltqt-mt -lX11

test: out/dialogs
	timeout 100 ./harness.sh out/dialogs

test-plugin: out/dialogs out/libqxim.so
	@echo "tqt: $$(git -C $(TQT) log -1 --format=%s)"
	timeout 100 ./harness.sh out/dialogs out/libqxim.so

clean:
	rm -f out/dialogs out/libqxim.so out/moc_context.cpp out/moc_plugin.cpp
