#include <stdio.h>
#include <stdlib.h>
#include <sys/mount.h>
#include <sys/utsname.h>
#include <sys/wait.h>
#include <unistd.h>

static void start_shell(void)
{
    pid_t child = fork();           /* Make a copy of this process. */

    if (child < 0) {
        perror("fork");
        sleep(1);
        return;
    }

    if (child == 0) {               /* We are the copy: */
        setsid();                   /* start a new session, */
        execl("/bin/busybox",       /* and become the shell. */
              "busybox", "cttyhack", "sh", (char *)NULL);
        perror("execl");            /* Only reached if execl failed. */
        _exit(1);
    }

    /* We are PID 1: wait until the shell ends. */
    while (wait(NULL) != child)
        ;
}

int main(void)
{
    mount("proc", "/proc", "proc", 0, NULL);
    mount("sysfs", "/sys", "sysfs", 0, NULL);
    mount("devtmpfs", "/dev", "devtmpfs", 0, NULL);

    /* Create /bin/ls, /bin/cat and so on, all pointing to BusyBox. */
    if (system("/bin/busybox --install -s /bin") != 0)
        printf("Could not install the BusyBox commands\n");

    struct utsname u;
    uname(&u);

    printf("\n");
    printf("==============================\n");
    printf("    Welcome to Tiny Linux!\n");
    printf("==============================\n");
    printf("Kernel: %s %s (%s)\n", u.sysname, u.release, u.machine);
    printf("Type 'poweroff -f' to switch off.\n\n");
    fflush(stdout);

    /* PID 1 must never exit, so start a new shell each time one ends. */
    for (;;)
        start_shell();
}
