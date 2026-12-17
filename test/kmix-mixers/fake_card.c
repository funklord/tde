/*
 * A sound card made of a text file, so that kmix and amixer can be given
 * controls and cards that come and go with no hardware, no kernel module and
 * no sound. $FAKE_CARDS/<n>/state is card <n>; its first line is the card's
 * name and each further line is one control:
 *
 *	<v|s>;<name>;<max>;<dB at 0, in 0.01 dB>;<left>;<right>
 *
 * v is a volume and s a switch. Replace the file by rename(2) and everyone
 * who has the card open gets the events a kernel would send; move the
 * directory away and the card is unplugged. It is an ALSA external control
 * plugin ("type fake"), and preloaded it also answers the two libasound
 * calls that ask the kernel which cards there are, and poll(2), which says
 * POLLNVAL of a card that is gone.
 */
#define _GNU_SOURCE
#include <alsa/asoundlib.h>
#include <alsa/control_external.h>
#include <dlfcn.h>
#include <errno.h>
#include <poll.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/file.h>
#include <sys/inotify.h>
#include <unistd.h>

#define MAX_CONTROLS 32

struct control {
	char type, name[64];
	long max, db_min, value[2];
};

struct state {
	char card_name[64];
	int count;
	struct control control[MAX_CONTROLS];
};

struct fake {
	snd_ctl_ext_t ext;
	int card;
	struct state seen;		/* what the events sent so far describe */
};

/* Which card, plus one, each descriptor we handed out is for. */
#define MAX_FDS 1024
static int card_of_fd[MAX_FDS];

static void path_of(char *out, size_t cap, int card, const char *file)
{
	const char *root = getenv("FAKE_CARDS");

	snprintf(out, cap, "%s/%d%s", root ? root : "/nonexistent", card, file);
}

static int state_read(int card, struct state *state)
{
	char path[512], line[256];
	FILE *file;

	memset(state, 0, sizeof(*state));
	path_of(path, sizeof(path), card, "/state");
	file = fopen(path, "r");
	if (!file)
		return -ENODEV;
	if (fgets(line, sizeof(line), file))
		sscanf(line, "%63[^\n]", state->card_name);
	while (state->count < MAX_CONTROLS && fgets(line, sizeof(line), file)) {
		struct control *c = &state->control[state->count];

		if (sscanf(line, "%c;%63[^;];%ld;%ld;%ld;%ld", &c->type, c->name,
		           &c->max, &c->db_min, &c->value[0], &c->value[1]) == 6)
			state->count++;
	}
	fclose(file);
	return 0;
}

static struct control *control_find(struct state *state, const char *name)
{
	for (int i = 0; i < state->count; i++)
		if (!strcmp(state->control[i].name, name))
			return &state->control[i];
	return NULL;
}

static int state_write(int card, const struct state *state)
{
	char path[512], temp[512];
	FILE *file;

	path_of(path, sizeof(path), card, "/state");
	path_of(temp, sizeof(temp), card, "/state.new");
	file = fopen(temp, "w");
	if (!file)
		return -ENODEV;
	fprintf(file, "%s\n", state->card_name);
	for (int i = 0; i < state->count; i++) {
		const struct control *c = &state->control[i];

		fprintf(file, "%c;%s;%ld;%ld;%ld;%ld\n", c->type, c->name, c->max,
		        c->db_min, c->value[0], c->value[1]);
	}
	fclose(file);
	return rename(temp, path) ? -errno : 0;
}

/* A key is the control's position in the file as it is now. */
static struct control *control_at(snd_ctl_ext_t *ext, snd_ctl_ext_key_t key, struct state *state)
{
	struct fake *fake = ext->private_data;

	if (state_read(fake->card, state) < 0 || key >= (unsigned long)state->count)
		return NULL;
	return &state->control[key];
}

static void fake_close(snd_ctl_ext_t *ext)
{
	if (ext->poll_fd >= 0 && ext->poll_fd < MAX_FDS)
		card_of_fd[ext->poll_fd] = 0;
	close(ext->poll_fd);
	free(ext->private_data);
}

static int fake_elem_count(snd_ctl_ext_t *ext)
{
	struct fake *fake = ext->private_data;
	struct state state;

	return state_read(fake->card, &state) < 0 ? 0 : state.count;
}

static void id_set(snd_ctl_elem_id_t *id, const char *name)
{
	snd_ctl_elem_id_set_interface(id, SND_CTL_ELEM_IFACE_MIXER);
	snd_ctl_elem_id_set_name(id, name);
}

static int fake_elem_list(snd_ctl_ext_t *ext, unsigned int offset, snd_ctl_elem_id_t *id)
{
	struct state state;
	struct control *c = control_at(ext, offset, &state);

	if (!c)
		return -EINVAL;
	id_set(id, c->name);
	return 0;
}

static snd_ctl_ext_key_t fake_find_elem(snd_ctl_ext_t *ext, const snd_ctl_elem_id_t *id)
{
	struct fake *fake = ext->private_data;
	struct state state;
	struct control *c;

	if (state_read(fake->card, &state) < 0)
		return SND_CTL_EXT_KEY_NOT_FOUND;
	c = control_find(&state, snd_ctl_elem_id_get_name(id));
	return c ? (snd_ctl_ext_key_t)(c - state.control) : SND_CTL_EXT_KEY_NOT_FOUND;
}

static int fake_get_attribute(snd_ctl_ext_t *ext, snd_ctl_ext_key_t key, int *type,
                              unsigned int *acc, unsigned int *count)
{
	struct state state;
	struct control *c = control_at(ext, key, &state);

	if (!c)
		return -ENOENT;
	*type = c->type == 's' ? SND_CTL_ELEM_TYPE_BOOLEAN : SND_CTL_ELEM_TYPE_INTEGER;
	*acc = SND_CTL_EXT_ACCESS_READWRITE;
	if (c->type == 'v' && c->db_min)
		*acc |= SND_CTL_EXT_ACCESS_TLV_READ | SND_CTL_EXT_ACCESS_TLV_CALLBACK;
	*count = 2;
	return 0;
}

static int fake_get_integer_info(snd_ctl_ext_t *ext, snd_ctl_ext_key_t key,
                                 long *min, long *max, long *step)
{
	struct state state;
	struct control *c = control_at(ext, key, &state);

	if (!c)
		return -ENOENT;
	*min = 0;
	*max = c->max;
	*step = 0;
	return 0;
}

static int fake_read_integer(snd_ctl_ext_t *ext, snd_ctl_ext_key_t key, long *value)
{
	struct state state;
	struct control *c = control_at(ext, key, &state);

	if (!c)
		return -ENOENT;
	value[0] = c->value[0];
	value[1] = c->value[1];
	return 0;
}

static int fake_write_integer(snd_ctl_ext_t *ext, snd_ctl_ext_key_t key, long *value)
{
	struct fake *fake = ext->private_data;
	struct state state;
	struct control *c = control_at(ext, key, &state);

	if (!c)
		return -ENOENT;
	if (c->value[0] == value[0] && c->value[1] == value[1])
		return 0;
	c->value[0] = value[0];
	c->value[1] = value[1];
	return state_write(fake->card, &state) < 0 ? -ENODEV : 1;
}

static int fake_tlv(snd_ctl_ext_t *ext, snd_ctl_ext_key_t key, int op_flag, unsigned int numid,
                    unsigned int *tlv, unsigned int tlv_size)
{
	struct state state;
	struct control *c = control_at(ext, key, &state);

	(void)numid;
	if (!c || op_flag != 0 || tlv_size < 4 * sizeof(*tlv))
		return -ENXIO;
	tlv[0] = SND_CTL_TLVT_DB_SCALE;
	tlv[1] = 2 * sizeof(*tlv);
	tlv[2] = (unsigned int)c->db_min;
	tlv[3] = (unsigned int)(-c->db_min / c->max);
	return 0;
}

static void fake_subscribe(snd_ctl_ext_t *ext, int subscribe)
{
	struct fake *fake = ext->private_data;
	char path[512];

	if (!subscribe)
		return;
	path_of(path, sizeof(path), fake->card, "");
	inotify_add_watch(ext->poll_fd, path, IN_MOVED_TO | IN_MOVE_SELF);
	state_read(fake->card, &fake->seen);
}

/* One difference between what was last told and what is, per call. */
static int fake_read_event(snd_ctl_ext_t *ext, snd_ctl_elem_id_t *id, unsigned int *event_mask)
{
	struct fake *fake = ext->private_data;
	struct state now;
	char drain[4096];

	while (read(ext->poll_fd, drain, sizeof(drain)) > 0)
		;
	if (state_read(fake->card, &now) < 0)
		return -EAGAIN;
	for (int i = 0; i < fake->seen.count; i++) {
		struct control *was = &fake->seen.control[i];
		struct control *c = control_find(&now, was->name);

		id_set(id, was->name);
		if (!c) {
			*event_mask = SND_CTL_EVENT_MASK_REMOVE;
			memmove(was, was + 1, (fake->seen.count - i - 1) * sizeof(*was));
			fake->seen.count--;
			return 1;
		}
		if (c->value[0] != was->value[0] || c->value[1] != was->value[1]) {
			*event_mask = SND_CTL_EVENT_MASK_VALUE;
			*was = *c;
			return 1;
		}
	}
	for (int i = 0; i < now.count; i++) {
		if (control_find(&fake->seen, now.control[i].name))
			continue;
		id_set(id, now.control[i].name);
		*event_mask = SND_CTL_EVENT_MASK_ADD;
		fake->seen.control[fake->seen.count++] = now.control[i];
		return 1;
	}
	return -EAGAIN;
}

static const snd_ctl_ext_callback_t fake_callback = {
	.close = fake_close,
	.elem_count = fake_elem_count,
	.elem_list = fake_elem_list,
	.find_elem = fake_find_elem,
	.get_attribute = fake_get_attribute,
	.get_integer_info = fake_get_integer_info,
	.read_integer = fake_read_integer,
	.write_integer = fake_write_integer,
	.subscribe_events = fake_subscribe,
	.read_event = fake_read_event,
};

SND_CTL_PLUGIN_DEFINE_FUNC(fake)
{
	snd_config_iterator_t i, next;
	struct fake *fake;
	struct state state;
	long card = 0;
	int err;

	(void)root;
	snd_config_for_each(i, next, conf) {
		snd_config_t *n = snd_config_iterator_entry(i);
		const char *id, *text;

		if (snd_config_get_id(n, &id) < 0 || strcmp(id, "card"))
			continue;
		if (snd_config_get_integer(n, &card) < 0 && snd_config_get_string(n, &text) >= 0)
			card = atol(text);
	}
	if (state_read(card, &state) < 0)
		return -ENOENT;
	fake = calloc(1, sizeof(*fake));
	if (!fake)
		return -ENOMEM;
	fake->card = card;
	fake->ext.version = SND_CTL_EXT_VERSION;
	fake->ext.card_idx = card;
	snprintf(fake->ext.id, sizeof(fake->ext.id), "%ld", card);
	strcpy(fake->ext.driver, "fake");
	snprintf(fake->ext.name, sizeof(fake->ext.name), "%.31s", state.card_name);
	snprintf(fake->ext.longname, sizeof(fake->ext.longname), "%s", state.card_name);
	strcpy(fake->ext.mixername, "fake");
	fake->ext.poll_fd = inotify_init1(IN_NONBLOCK | IN_CLOEXEC);
	fake->ext.callback = &fake_callback;
	fake->ext.tlv.c = fake_tlv;
	fake->ext.private_data = fake;
	err = snd_ctl_ext_create(&fake->ext, name, mode);
	if (err < 0) {
		close(fake->ext.poll_fd);
		free(fake);
		return err;
	}
	if (fake->ext.poll_fd >= 0 && fake->ext.poll_fd < MAX_FDS)
		card_of_fd[fake->ext.poll_fd] = card + 1;
	*handlep = fake->ext.handle;
	return 0;
}
SND_CTL_PLUGIN_SYMBOL(fake);

int snd_card_next(int *card)
{
	char path[512];

	for (int n = *card + 1; n < 32; n++) {
		path_of(path, sizeof(path), n, "/state");
		if (!access(path, R_OK)) {
			*card = n;
			return 0;
		}
	}
	*card = -1;
	return 0;
}

/* The plugin's card id is its number. */
int snd_card_get_index(const char *text)
{
	return atoi(text);
}

int poll(struct pollfd *fds, nfds_t count, int timeout)
{
	static int (*real)(struct pollfd *, nfds_t, int);
	char path[512];
	int ready;

	if (!real)
		*(void **)&real = dlsym(RTLD_NEXT, "poll");
	ready = real(fds, count, timeout);
	for (nfds_t i = 0; i < count; i++) {
		int fd = fds[i].fd;

		if (fd < 0 || fd >= MAX_FDS || !card_of_fd[fd])
			continue;
		path_of(path, sizeof(path), card_of_fd[fd] - 1, "/state");
		if (!access(path, R_OK))
			continue;
		if (!fds[i].revents)
			ready++;
		fds[i].revents = POLLERR | POLLNVAL;
	}
	return ready;
}
