/* Preloaded into tdekbdledsync so that it runs without root, a console or a
 * keyboard: event0 is a keyboard, every other input node is absent, and the
 * active VT is 7. Writes of LED states go to /dev/null. */
#define _GNU_SOURCE
#include <dlfcn.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/input.h>
#include <linux/kd.h>
#include <linux/vt.h>
#include <stdarg.h>
#include <string.h>

int open(const char *path, int flags, ...)
{
	static int (*real)(const char *, int, ...);
	va_list ap;
	int mode;

	if (!real) real = (int (*)(const char *, int, ...))dlsym(RTLD_NEXT, "open");
	va_start(ap, flags);
	mode = (flags & O_CREAT) ? va_arg(ap, int) : 0;
	va_end(ap);
	if (strncmp(path, "/dev/input/event", 16) == 0 && strcmp(path + 16, "0") != 0) {
		errno = ENOENT;
		return -1;
	}
	if (strncmp(path, "/dev/input/", 11) == 0 || strncmp(path, "/dev/tty", 8) == 0) {
		path = "/dev/null";
		flags = O_RDWR;
	}
	return real(path, flags, mode);
}

int ioctl(int fd, unsigned long request, ...)
{
	va_list ap;
	void *arg;

	(void)fd;
	va_start(ap, request);
	arg = va_arg(ap, void *);
	va_end(ap);
	if (request == KDGKBTYPE) {
		*(char *)arg = KB_101;
	} else if (request == VT_GETSTATE) {
		((struct vt_stat *)arg)->v_active = 7;
	} else if (_IOC_TYPE(request) == 'E' && _IOC_NR(request) == _IOC_NR(EVIOCGID)) {
		((struct input_id *)arg)->vendor = 1;
		((struct input_id *)arg)->product = 1;
	} else if (_IOC_TYPE(request) == 'E' && _IOC_NR(request) == 0x20 + EV_KEY) {
		memset(arg, 0xff, _IOC_SIZE(request));
	} else if (_IOC_TYPE(request) == 'E') {
		strcpy((char *)arg, "fake");
	} else {
		errno = ENOTTY;
		return -1;
	}
	return 0;
}
