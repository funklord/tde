// dialogs N -- open and close N dialogs with a text field, one at a time, and
// say how much data the process holds after the first and after the last. A
// character is composed in both. Exits 0 when nothing was lost and both were
// typed right. Each dialog lasts a moment, so the run is bounded by N.
#include <tqapplication.h>
#include <tqdialog.h>
#include <tqlineedit.h>
#include <stdio.h>
#include <stdlib.h>
#include <unistd.h>
#include <X11/Xlib.h>

static long data_kb()
{
	char line[200];
	long kb = 0;
	FILE *f = fopen("/proc/self/status", "r");

	while (f && fgets(line, sizeof(line), f))
		sscanf(line, "VmData: %ld", &kb);
	if (f)
		fclose(f);
	return kb;
}

static void wait_ms(TQApplication &app, int ms)
{
	for (int i = 0; i < ms; i += 5) {
		app.processEvents();
		usleep(5000);
	}
}

int main(int argc, char **argv)
{
	TQApplication app(argc, argv);
	int dialogs = argc > 1 ? atoi(argv[1]) : 60, mistyped = 0;
	long first = 0, last = 0;

	for (int i = 0; i < dialogs; i++) {
		TQDialog *dialog = new TQDialog(0, 0, false);
		TQLineEdit *edit = new TQLineEdit(dialog);

		dialog->show();
		app.processEvents();
		XSetInputFocus(tqt_xdisplay(), dialog->winId(), RevertToParent, CurrentTime);
		wait_ms(app, 50);
		if (i == 0 || i == dialogs - 1) {
			dialog->setActiveWindow();
			edit->setFocus();
			if (system("xdotool key Multi_key apostrophe e x") != 0)
				return 2;
			wait_ms(app, 1000);
			mistyped += edit->text() != TQString::fromUtf8("\xc3\xa9x");
		}
		delete dialog;
		app.processEvents();
		last = data_kb();
		if (i == 0)
			first = last;
	}
	printf("data after 1 dialog %ld KB, after %d dialogs %ld KB; %d of 2 typed wrong\n",
	       first, dialogs, last, mistyped);
	return mistyped || last - first > 1000;
}
