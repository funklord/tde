// The preloaded half of the test: TDEApplication::startKdeinit(), with
// whatever it calls that is private to tdeapplication.cpp, taken from the
// tdelibs clone as checked out (extract.cpp, written by the Makefile).
// libtdecore reaches startKdeinit() through its PLT, so preloading this
// replaces that one function and nothing else in the installed library.
#include <sys/types.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <sys/wait.h>
#include <errno.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include <tqfile.h>

#include <dcopclient.h>
#include <tdeapplication.h>
#include <tdeinstance.h>
#include <tdeglobal.h>
#include <tdestandarddirs.h>
#include <klockfile.h>

#include "extract.cpp"
