/* ThisForOldPc slstatus configuration.
 *
 * Build-time input, not deployed. install.sh copies this over config.def.h
 * inside the vendored slstatus tree and builds it to /usr/local/bin/slstatus.
 *
 * slstatus writes one line into the root window name. dwm reads it through
 * its status2d patch, so the colour codes below are literal text that dwm
 * parses. Each segment function returns a complete, already coloured block
 * and an empty string when the data is unavailable, which keeps a desktop
 * without a battery or a wifi card clean instead of printing "n/a".
 *
 * Palette: darkmatter red
 *   base    #0B0D10   overlay #2C313A   text    #E8E3D9
 *   subtext #8A8F98   accent  #E5484D   ember   #E8833A
 */

/* Slower than the default second: this is a C binary on an old CPU and the
 * numbers do not need to change ten times a minute. */
const unsigned int interval = 2000;

/* Empty, so a missing value prints nothing instead of a placeholder. */
static const char unknown_str[] = "";

#define MAXLEN 2048

#define C_LABEL "^c#8A8F98^"
#define C_VALUE "^c#E8E3D9^"
#define C_ACCENT "^c#E5484D^"
#define C_EMBER "^c#E8833A^"
#define C_SEP "^c#2C313A^"
#define C_RESET "^d^"
#define SEP " " C_SEP "| "

#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>
#include <dirent.h>

/* Battery first, because a laptop without it needs no segment at all. The
 * name is discovered instead of assumed: probing a missing BAT0 makes
 * slstatus print a warning to stderr on every refresh. */
static const char *
tfop_bat(const char *unused)
{
	static char out[160];
	static char bat[32];
	const char *perc = NULL, *state;
	const char *colour = C_VALUE;
	char path[128];
	struct dirent *ent;
	DIR *dir;
	int pct;

	if (!bat[0]) {
		dir = opendir("/sys/class/power_supply");
		if (dir) {
			while ((ent = readdir(dir))) {
				if (strncmp(ent->d_name, "BAT", 3) != 0)
					continue;
				if (strlen(ent->d_name) >= sizeof(bat))
					continue;
				snprintf(path, sizeof(path),
				         "/sys/class/power_supply/%.40s/capacity",
				         ent->d_name);
				if (access(path, R_OK) != 0)
					continue;
				memcpy(bat, ent->d_name, strlen(ent->d_name) + 1);
				break;
			}
			closedir(dir);
		}
	}

	if (!bat[0])
		return "";

	perc = battery_perc(bat);
	if (!perc)
		return "";

	pct = atoi(perc);
	if (pct <= 10)
		colour = C_ACCENT;
	else if (pct <= 25)
		colour = C_EMBER;

	state = battery_state(bat);
	if (state && state[0] == '+')
		snprintf(out, sizeof(out), "%sbat %s%s%%%s+%s", C_LABEL, colour, perc, C_LABEL, SEP);
	else
		snprintf(out, sizeof(out), "%sbat %s%s%%%s", C_LABEL, colour, perc, SEP);

	return out;
}

static const char *
tfop_ram(const char *unused)
{
	static char out[96];
	const char *perc = ram_perc(NULL);

	if (!perc)
		return "";

	snprintf(out, sizeof(out), "%sram %s%s%%%s", C_LABEL, C_VALUE, perc, SEP);
	return out;
}

static const char *
tfop_cpu(const char *unused)
{
	static char out[96];
	const char *perc = cpu_perc(NULL);

	if (!perc)
		return "";

	snprintf(out, sizeof(out), "%scpu %s%02d%%%s", C_LABEL, C_VALUE, atoi(perc), SEP);
	return out;
}

static const char *
tfop_disk(const char *unused)
{
	static char out[96];
	const char *perc = disk_perc("/");

	if (!perc)
		return "";

	snprintf(out, sizeof(out), "%sdsk %s%s%%%s", C_LABEL, C_VALUE, perc, SEP);
	return out;
}

/* Only shown when a wireless interface exists and reports a signal. */
static const char *
tfop_wifi(const char *unused)
{
	static char out[96];
	static char iface[16];
	DIR *dir;
	struct dirent *ent;
	const char *perc = NULL;

	if (!iface[0]) {
		dir = opendir("/sys/class/net");
		if (dir) {
			while ((ent = readdir(dir))) {
				size_t n;

				if (strncmp(ent->d_name, "wl", 2) != 0)
					continue;
				n = strlen(ent->d_name);
				if (n >= sizeof(iface))
					continue;
				memcpy(iface, ent->d_name, n + 1);
				break;
			}
			closedir(dir);
		}
	}

	if (!iface[0])
		return "";

	perc = wifi_perc(iface);
	if (!perc)
		return "";

	snprintf(out, sizeof(out), "%swifi %s%s%%%s", C_LABEL, C_VALUE, perc, SEP);
	return out;
}

static const char *
tfop_clock(const char *unused)
{
	static char out[128];
	const char *now = datetime("%a %d %b %H:%M");

	if (!now)
		return "";

	snprintf(out, sizeof(out), "%s%s%s", C_VALUE, now, C_RESET);
	return out;
}

static const struct arg args[] = {
	/* function    format  argument */
	{ tfop_bat,   "%s",   NULL },
	{ tfop_ram,   "%s",   NULL },
	{ tfop_cpu,   "%s",   NULL },
	{ tfop_disk,  "%s",   NULL },
	{ tfop_wifi,  "%s",   NULL },
	{ tfop_clock, "%s",   NULL },
};
