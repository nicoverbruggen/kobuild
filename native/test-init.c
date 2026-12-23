// PID 1 for a single headless Kobo adapter test under qemu-system-arm.
// Pass arguments and environment as NUL-separated strings, without a shell.
#include <fcntl.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/mount.h>
#include <sys/reboot.h>
#include <sys/wait.h>
#include <unistd.h>

static void finish(int status)
{
    printf("\nKOBUILD_TEST_EXIT=%d\n", status);
    fflush(stdout);
    reboot(RB_POWER_OFF);
    _exit(125);
}

int main(void)
{
    mount("devtmpfs", "/dev", "devtmpfs", 0, NULL);
    int console = open("/dev/console", O_RDWR);
    if (console < 0)
        finish(125);
    for (int i = 0; i < 3; ++i)
        dup2(console, i);
    if (mount("proc", "/proc", "proc", 0, NULL) != 0)
        finish(125);

    FILE *request = fopen("/request", "r");
    if (!request)
        finish(125);
    char *args[64];
    int count = 0;
    for (;;) {
        char *value = NULL;
        size_t size = 0;
        if (getdelim(&value, &size, 0, request) < 0)
            break;
        if (*value == '/') {
            if (count == 63)
                finish(125);
            args[count++] = value;
        } else if (count || putenv(value)) {
            finish(125);
        }
    }
    fclose(request);
    if (!count)
        finish(125);
    args[count] = NULL;
    pid_t pid = fork();
    if (pid == 0) {
        execv(args[0], args);
        perror(args[0]);
        _exit(126);
    }
    int status;
    if (pid < 0 || waitpid(pid, &status, 0) != pid)
        finish(125);
    if (WIFSIGNALED(status)) {
        printf("Guest test received signal %d\n", WTERMSIG(status));
        finish(128 + WTERMSIG(status));
    }
    if (!WIFEXITED(status))
        finish(125);
    finish(WEXITSTATUS(status));
}
