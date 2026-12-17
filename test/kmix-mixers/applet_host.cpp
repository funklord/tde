// applet_host APPLET.so -- show KMix's panel applet in a window of its own,
// without a panel, so that the harness can watch it. Ends with the harness.
#include <dlfcn.h>
#include <stdio.h>

#include <tdeaboutdata.h>
#include <tdeapplication.h>
#include <tdecmdlineargs.h>
#include <dcopclient.h>
#include <kpanelapplet.h>

int main(int argc, char **argv)
{
	TDEAboutData about("applet_host", "applet_host", "1");
	char *no_args[] = { argv[0], nullptr };

	TDECmdLineArgs::init(1, no_args, &about);
	TDEApplication app;
	app.dcopClient()->registerAs("applet_host", false);
	void *library = argc > 1 ? dlopen(argv[1], RTLD_NOW | RTLD_GLOBAL) : nullptr;
	if (!library) {
		fprintf(stderr, "applet_host: %s\n", argc > 1 ? dlerror() : "no applet named");
		return 1;
	}
	typedef KPanelApplet *init_function(TQWidget *, const TQString &);
	init_function *init = (init_function *)dlsym(library, "init");
	if (!init)
		return 1;
	KPanelApplet *applet = init(nullptr, "kmixappletrc");
	applet->resize(300, 48);
	applet->move(500, 0);
	app.setMainWidget(applet);
	applet->show();
	return app.exec();
}
