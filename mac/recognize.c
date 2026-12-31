#include "tinyasr.h"
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

static int drain(tinyasr_file *file) {
    const char *json;
    while ((json = tinyasr_file_next(file))) {
        if (puts(json) < 0) return 0;
    }
    return 1;
}

// stdin is mono f32le at 16 kHz. Emit JSON arrays, one per decoder chunk.
int main(int argc, char **argv) {
    if (argc != 4) return 2;
    char err[512] = {0};
    tinyasr_models *model = tinyasr_load_file(argv[1], argv[2], err, sizeof err);
    if (!model) {fprintf(stderr,"%s\n", err); return 3;}
    tinyasr_set_threads(model, 4);
    tinyasr_file *file = tinyasr_file_new(model,"vi",4,err,sizeof err);
    if (!file) {fprintf(stderr,"%s\n", err); tinyasr_free(model); return 4;}
    if (argv[3][0]) tinyasr_file_set_context(file,argv[3],NULL,NULL,0);
    float buffer[32000];
    size_t count;
    int ok = 1;
    while ((count = fread(buffer,sizeof(float),32000,stdin))) {
        tinyasr_file_push(file,buffer,count);
        if (!drain(file)) {ok=0; break;}
    }
    tinyasr_file_finish(file);
    ok = ok && drain(file) && !ferror(stdin) && !fflush(stdout);
    tinyasr_file_free(file);
    tinyasr_free(model);
    return ok ? 0 : 5;
}
