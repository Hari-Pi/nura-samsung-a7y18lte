// SPDX-License-Identifier: MIT
// a7y18lte: double tap to wake. While the display is off, take the touchscreen
// exclusively (EVIOCGRAB) so stray touches (pocket, hand) no longer count as
// activity and wake the screen; wake only on a double tap. The power key is a
// different input device and is unaffected. Runs as root.
// usage: a7-touch-wake            run the service
//        a7-touch-wake --wake     wake the screen once (test)
//        a7-touch-wake --detect   read input events on stdin, print double taps (test)
#include <dirent.h>
#include <fcntl.h>
#include <glob.h>
#include <grp.h>
#include <linux/input.h>
#include <poll.h>
#include <pwd.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/stat.h>
#include <sys/wait.h>
#include <unistd.h>

#define MAX_TAP_US  300000	/* finger down for at most this long */
#define MAX_GAP_US  450000	/* first lift to second touch */
#define MAX_DIST    200		/* touch units between the two taps */

struct taps {
	long long down, lift;	/* lift = 0: no first tap yet */
	int x, y, lx, ly;
};

/* Feed one event; returns 1 when it completes a double tap. */
static int feed(struct taps *t, const struct input_event *e)
{
	long long now = e->input_event_sec * 1000000LL + e->input_event_usec;

	if (e->type == EV_ABS && e->code == ABS_X)
		t->x = e->value;
	else if (e->type == EV_ABS && e->code == ABS_Y)
		t->y = e->value;
	else if (e->type == EV_KEY && e->code == BTN_TOUCH && e->value == 1)
		t->down = now;
	else if (e->type == EV_KEY && e->code == BTN_TOUCH && e->value == 0) {
		if (!t->down || now - t->down > MAX_TAP_US) {
			t->lift = 0;
			return 0;
		}
		if (t->lift && t->down - t->lift <= MAX_GAP_US &&
		    abs(t->x - t->lx) + abs(t->y - t->ly) <= MAX_DIST) {
			t->lift = 0;
			return 1;
		}
		t->lift = now;
		t->lx = t->x;
		t->ly = t->y;
	}
	return 0;
}

static int open_touchscreen(void)
{
	glob_t g;
	int fd = -1;

	if (glob("/dev/input/event*", 0, NULL, &g))
		return -1;
	for (size_t i = 0; i < g.gl_pathc && fd < 0; i++) {
		unsigned char bits[(ABS_MAX + 8) / 8] = { 0 };
		int f = open(g.gl_pathv[i], O_RDONLY | O_NONBLOCK | O_CLOEXEC);

		if (f < 0)
			continue;
		if (ioctl(f, EVIOCGBIT(EV_ABS, sizeof(bits)), bits) >= 0 &&
		    (bits[ABS_MT_POSITION_X / 8] >> (ABS_MT_POSITION_X % 8) & 1)) {
			printf("double tap to wake on %s\n", g.gl_pathv[i]);
			fd = f;
		} else {
			close(f);
		}
	}
	globfree(&g);
	return fd;
}

static int display_off(const glob_t *dpms)
{
	for (size_t i = 0; i < dpms->gl_pathc; i++) {
		char s[8] = { 0 };
		int f = open(dpms->gl_pathv[i], O_RDONLY | O_CLOEXEC);

		if (f < 0)
			continue;
		ssize_t n = read(f, s, sizeof(s) - 1);

		close(f);
		if (n >= 3 && !strncmp(s, "Off", 3))
			return 1;
	}
	return 0;
}

/* Ask the shell of every graphical session to leave screen blanking. */
static void wake(void)
{
	glob_t g;

	if (glob("/run/user/*/wayland-0", 0, NULL, &g))
		return;
	for (size_t i = 0; i < g.gl_pathc; i++) {
		char dir[256], bus[320];
		struct stat st;
		char *slash;

		snprintf(dir, sizeof(dir), "%s", g.gl_pathv[i]);
		slash = strrchr(dir, '/');
		if (!slash)
			continue;
		*slash = 0;
		if (stat(dir, &st) || !st.st_uid)
			continue;
		snprintf(bus, sizeof(bus), "unix:path=%s/bus", dir);

		pid_t pid = fork();

		if (pid == 0) {
			struct passwd *pw = getpwuid(st.st_uid);

			if (!pw || initgroups(pw->pw_name, pw->pw_gid) ||
			    setgid(pw->pw_gid) || setuid(st.st_uid))
				_exit(1);
			setenv("XDG_RUNTIME_DIR", dir, 1);
			setenv("DBUS_SESSION_BUS_ADDRESS", bus, 1);
			if (!freopen("/dev/null", "w", stdout))
				_exit(1);
			execlp("gdbus", "gdbus", "call", "-e", "-t", "5",
			       "-d", "org.gnome.ScreenSaver", "-o", "/org/gnome/ScreenSaver",
			       "-m", "org.gnome.ScreenSaver.SetActive", "false", (char *)NULL);
			_exit(127);
		}
		if (pid > 0)
			waitpid(pid, NULL, 0);
	}
	globfree(&g);
}

int main(int argc, char **argv)
{
	struct taps t = { 0 };
	struct input_event e[64];
	glob_t dpms;
	int fd, grabbed = 0;

	setvbuf(stdout, NULL, _IOLBF, 0);
	if (argc > 1 && !strcmp(argv[1], "--wake")) {
		wake();
		return 0;
	}
	if (argc > 1 && !strcmp(argv[1], "--detect")) {
		while (fread(e, sizeof(e[0]), 1, stdin) == 1)
			if (feed(&t, e))
				puts("double tap");
		return 0;
	}

	if (glob("/sys/class/drm/card*-*/dpms", 0, NULL, &dpms)) {
		fputs("no display connector\n", stderr);
		return 1;
	}
	fd = open_touchscreen();
	if (fd < 0) {
		fputs("no touchscreen\n", stderr);
		return 1;
	}

	for (;;) {
		int off = display_off(&dpms);

		if (off != grabbed) {
			if (ioctl(fd, EVIOCGRAB, off) == 0)
				grabbed = off;
			while (read(fd, e, sizeof(e)) > 0)
				;
			memset(&t, 0, sizeof(t));
		}
		if (!grabbed) {
			usleep(150000);
			continue;
		}

		struct pollfd p = { .fd = fd, .events = POLLIN };

		if (poll(&p, 1, 300) <= 0)
			continue;
		if (p.revents & (POLLERR | POLLHUP))
			return 1;	/* device gone: systemd restarts us */

		ssize_t n = read(fd, e, sizeof(e));

		for (ssize_t i = 0; i < n / (ssize_t)sizeof(e[0]); i++) {
			if (!feed(&t, &e[i]))
				continue;
			puts("double tap: waking");
			if (ioctl(fd, EVIOCGRAB, 0) == 0)
				grabbed = 0;
			wake();
			/* give the display time to come on before looking again */
			usleep(500000);
			break;
		}
	}
}
