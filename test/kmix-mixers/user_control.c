/*
 * user_control CARD NAME -- add a stereo volume of one's own to a real card,
 * the way an ALSA softvol does: 0 to 255, -51 dB to 0, no switch. Nothing
 * plays through it. It goes when stdin closes.
 */
#include <alsa/asoundlib.h>
#include <stdio.h>
#include <unistd.h>

int main(int argc, char **argv)
{
	unsigned int tlv[4] = { SND_CTL_TLVT_DB_SCALE, 2 * sizeof(int), (unsigned int)-5100, 20 };
	snd_ctl_elem_info_t *info;
	snd_ctl_elem_value_t *value;
	snd_ctl_elem_id_t *id;
	snd_ctl_t *ctl;
	char name[32], c;
	int err;

	if (argc != 3)
		return 2;
	snd_ctl_elem_info_alloca(&info);
	snd_ctl_elem_value_alloca(&value);
	snd_ctl_elem_id_alloca(&id);
	snprintf(name, sizeof(name), "hw:%s", argv[1]);
	err = snd_ctl_open(&ctl, name, 0);
	if (err >= 0) {
		snd_ctl_elem_info_set_interface(info, SND_CTL_ELEM_IFACE_MIXER);
		snd_ctl_elem_info_set_name(info, argv[2]);
		err = snd_ctl_add_integer_elem_set(ctl, info, 1, 2, 0, 255, 1);
	}
	if (err >= 0) {
		snd_ctl_elem_info_get_id(info, id);
		snd_ctl_elem_value_set_id(value, id);
		snd_ctl_elem_value_set_integer(value, 0, 204);
		snd_ctl_elem_value_set_integer(value, 1, 204);
		err = snd_ctl_elem_write(ctl, value);
	}
	if (err >= 0)
		err = snd_ctl_elem_tlv_write(ctl, id, tlv);
	if (err >= 0)
		err = snd_ctl_elem_unlock(ctl, id);	/* or only we could set it */
	if (err < 0) {
		fprintf(stderr, "user_control: %s: %s\n", name, snd_strerror(err));
		return 1;
	}
	while (read(0, &c, 1) > 0)
		;
	snd_ctl_elem_remove(ctl, id);
	snd_ctl_close(ctl);
	return 0;
}
