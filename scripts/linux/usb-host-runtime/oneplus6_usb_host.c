// SPDX-License-Identifier: GPL-2.0-only
/* Temporary live-DT change; caller must unbind DWC3 before insertion/removal. */
#include <linux/module.h>
#include <linux/of.h>
#include <linux/string.h>

static struct of_changeset changes;
static struct device_node *node;
static bool applied;

static int __init host_init(void)
{
	const char *mode;
	int ret;

	if (!of_machine_is_compatible("oneplus,enchilada"))
		return -ENODEV;
	node = of_find_node_by_path("/soc@0/usb@a6f8800/usb@a600000");
	if (!node)
		return -ENODEV;
	ret = of_property_read_string(node, "dr_mode", &mode);
	if (ret || strcmp(mode, "peripheral")) {
		of_node_put(node);
		return -EINVAL;
	}
	of_changeset_init(&changes);
	ret = of_changeset_update_prop_string(&changes, node, "dr_mode", "host");
	if (!ret)
		ret = of_changeset_apply(&changes);
	if (ret) {
		of_changeset_destroy(&changes);
		of_node_put(node);
		return ret;
	}
	applied = true;
	pr_info("oneplus6_usb_host: temporary dr_mode=host applied\n");
	return 0;
}

static void __exit host_exit(void)
{
	if (applied) {
		if (of_changeset_revert(&changes)) {
			pr_err("oneplus6_usb_host: DT revert failed; reboot to restore boot DT\n");
			return;
		}
		of_changeset_destroy(&changes);
		of_node_put(node);
	}
}

module_init(host_init);
module_exit(host_exit);
MODULE_LICENSE("GPL");
MODULE_DESCRIPTION("OnePlus 6 temporary host role DT experiment");
