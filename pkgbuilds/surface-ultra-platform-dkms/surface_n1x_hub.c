// SPDX-License-Identifier: GPL-2.0+
/*
 * SSAM client registry for the Surface Laptop Ultra (NVIDIA N1X, MSHW0733).
 *
 * Standalone counterpart of the MSHW0733 entry we used to patch into
 * surface_aggregator_registry: binds the same ACPI platform hub device and
 * registers the battery/AC, thermal profile, sensor and fan clients. It only
 * uses exported SSAM bus API, so in-tree registry changes do not affect it.
 * The node definitions match v7.2.8 surface_aggregator_registry.c.
 */

#include <linux/dmi.h>
#include <linux/acpi.h>
#include <linux/kernel.h>
#include <linux/module.h>
#include <linux/platform_device.h>
#include <linux/property.h>

#include <linux/surface_aggregator/device.h>

static const struct software_node ssam_n1x_node_root = {
	.name = "ssam_n1x_platform_hub",
};

/* AC adapter. */
static const struct software_node ssam_n1x_node_bat_ac = {
	.name = "ssam:01:02:01:01:01",
	.parent = &ssam_n1x_node_root,
};

/* Primary battery. */
static const struct software_node ssam_n1x_node_bat_main = {
	.name = "ssam:01:02:01:01:00",
	.parent = &ssam_n1x_node_root,
};

/* Platform profile with fan profile switching. */
static const struct property_entry ssam_n1x_node_tmp_perf_profile_has_fan[] = {
	PROPERTY_ENTRY_BOOL("has_fan"),
	{ }
};

static const struct software_node ssam_n1x_node_tmp_perf_profile_with_fan = {
	.name = "ssam:01:03:01:00:01",
	.parent = &ssam_n1x_node_root,
	.properties = ssam_n1x_node_tmp_perf_profile_has_fan,
};

/* Thermal sensors. */
static const struct software_node ssam_n1x_node_tmp_sensors = {
	.name = "ssam:01:03:01:00:02",
	.parent = &ssam_n1x_node_root,
};

/* Fan speed function. */
static const struct software_node ssam_n1x_node_fan_speed = {
	.name = "ssam:01:05:01:01:01",
	.parent = &ssam_n1x_node_root,
};

static const struct software_node *ssam_n1x_node_group[] = {
	&ssam_n1x_node_root,
	&ssam_n1x_node_bat_ac,
	&ssam_n1x_node_bat_main,
	&ssam_n1x_node_tmp_perf_profile_with_fan,
	&ssam_n1x_node_tmp_sensors,
	&ssam_n1x_node_fan_speed,
	NULL,
};

static int ssam_n1x_hub_probe(struct platform_device *pdev)
{
	struct ssam_controller *ctrl;
	struct fwnode_handle *root;
	int status;

	if (!dmi_match(DMI_SYS_VENDOR, "Microsoft Corporation") ||
	    !dmi_match(DMI_PRODUCT_NAME, "Microsoft Surface Laptop Ultra"))
		return -ENODEV;

	/*
	 * Link to the controller so our clients are removed before it and
	 * suspend/resume is ordered after it (as the in-tree registry does).
	 */
	ctrl = ssam_client_bind(&pdev->dev);
	if (IS_ERR(ctrl))
		return PTR_ERR(ctrl) == -ENODEV ? -EPROBE_DEFER : PTR_ERR(ctrl);

	status = software_node_register_node_group(ssam_n1x_node_group);
	if (status)
		return status;

	root = software_node_fwnode(&ssam_n1x_node_root);
	if (!root) {
		software_node_unregister_node_group(ssam_n1x_node_group);
		return -ENOENT;
	}

	set_secondary_fwnode(&pdev->dev, root);

	status = __ssam_register_clients(&pdev->dev, ctrl, root);
	if (status) {
		set_secondary_fwnode(&pdev->dev, NULL);
		software_node_unregister_node_group(ssam_n1x_node_group);
	}

	return status;
}

static void ssam_n1x_hub_remove(struct platform_device *pdev)
{
	ssam_remove_clients(&pdev->dev);
	set_secondary_fwnode(&pdev->dev, NULL);
	software_node_unregister_node_group(ssam_n1x_node_group);
}

static const struct acpi_device_id ssam_n1x_hub_acpi_match[] = {
	{ "MSHW0733", 0 },	/* Surface Laptop Ultra (NVIDIA N1X) */
	{ },
};
MODULE_DEVICE_TABLE(acpi, ssam_n1x_hub_acpi_match);

static struct platform_driver ssam_n1x_hub_driver = {
	.probe = ssam_n1x_hub_probe,
	.remove = ssam_n1x_hub_remove,
	.driver = {
		.name = "surface_n1x_hub",
		.acpi_match_table = ssam_n1x_hub_acpi_match,
		.probe_type = PROBE_PREFER_ASYNCHRONOUS,
	},
};
module_platform_driver(ssam_n1x_hub_driver);

MODULE_DESCRIPTION("SSAM client registry for the Surface Laptop Ultra (NVIDIA N1X)");
MODULE_LICENSE("GPL");
