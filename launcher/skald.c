// SPDX-License-Identifier: GPL-3.0-or-later
/*
 * Skald's launcher: a stand-in for `sailfish-qml skald` that sets one
 * environment variable first.
 *
 * GStreamer streams through libsoup3, which speaks HTTP/2 over HTTPS. When
 * playback pauses the download (buffer full) the HTTP/2 stream never
 * resumes, so long tracks stopped after ~80 s. SOUP_FORCE_HTTP1 makes
 * libsoup use HTTP/1.1, which resumes fine. Sailjail can't set environment
 * variables and only lets the Exec binary into the sandbox, so it has to be
 * done here, before anything loads libsoup.
 *
 * Plain C with dlopen, so it builds with any aarch64 Linux C compiler and no
 * Qt or Sailfish headers: SailfishApp::main(int &argc, char **argv) is
 * called through its mangled name. It names the app after this binary, so
 * /usr/bin/skald loads /usr/share/skald/qml/skald.qml.
 */
#include <dlfcn.h>
#include <stdio.h>
#include <stdlib.h>

typedef int (*sailfishapp_main_fn)(int *argc, char **argv);

int main(int argc, char **argv)
{
    setenv("SOUP_FORCE_HTTP1", "1", 1);

    void *lib = dlopen("libsailfishapp.so.1", RTLD_NOW | RTLD_GLOBAL);
    if (!lib) {
        fprintf(stderr, "skald: %s\n", dlerror());
        return 1;
    }
    sailfishapp_main_fn sailfishapp_main =
        (sailfishapp_main_fn)dlsym(lib, "_ZN11SailfishApp4mainERiPPc");
    if (!sailfishapp_main) {
        fprintf(stderr, "skald: SailfishApp::main not found: %s\n", dlerror());
        return 1;
    }
    /* A C++ int& is passed as a pointer. */
    return sailfishapp_main(&argc, argv);
}
