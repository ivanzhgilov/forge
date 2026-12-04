#include <libguile.h>

static void run_cli(void *data, int argc, char **argv)
{
    (void)data;
    (void)argc;
    (void)argv;

    scm_c_eval_string(
        "(set! %load-compiled-path "
        "  (cons (string-append (dirname (dirname (readlink \"/proc/self/exe\"))) "
        "                       \"/lib/forge\") "
        "        %load-compiled-path))");

    scm_c_use_module("forge cli");
    SCM main_proc = scm_c_public_ref("forge cli", "main");
    scm_call_1(main_proc, scm_program_arguments());
}

int main(int argc, char **argv)
{
    scm_boot_guile(argc, argv, run_cli, NULL);
    return 0;
}
