# make test PROGRAM=<path>     a build of tdekbdledsync: the patched one
#                              passes, stock fails. The installed one is
#                              setuid and not readable, so it cannot be named.

.PHONY: all test clean
all: out/fake_console.so

out/fake_console.so: fake_console.c
	mkdir -p out
	$(CC) -Os -Wall -Wextra -shared -fPIC -o $@ $< -ldl

test: out/fake_console.so
	@[ -n "$(PROGRAM)" ] || { echo "name the program: make test PROGRAM=<path>" >&2; exit 2; }
	timeout 300 ./harness.sh $(PROGRAM)

clean:
	rm -f out/fake_console.so
