// SPDX-License-Identifier: GPL-2.0
/*
 * NVIDIA N1X/GB10 UART input clock fix-up (NVDA0240, 8250_mtk).
 *
 * The UART input clock is 52 MHz, but 8250_mtk has no clock on ACPI and
 * assumes 26 MHz, so every baud rate comes out doubled on the wire. The
 * Surface SAM EC (MSHW0084) sits behind such a UART at 4 Mbaud and does not
 * answer. Raw MMIO sweeps found the EC replies only at 12.3..13.3 UART
 * clocks per bit, i.e. a ~52 MHz clock.
 *
 * 8250_mtk computes its divisors from port->uartclk on every set_termios, so
 * correcting uartclk before surface_aggregator opens the port is enough.
 *
 * Why 55 MHz and not 52: mtk8250_set_termios() computes the fractional
 * divisor as (port->uartclk * 100) / baud / quot in unsigned int, which
 * overflows above ~42.9 MHz. At 52 MHz / 4 Mbaud that gives FRACDIV_L=0x15
 * (~13.3 clocks/bit, the edge of the working window). Any clock in
 * 54.95..55.149 MHz yields exactly the registers the EC was verified with
 * (HIGHS 3, DLL 1, SAMPLE_COUNT 12, SAMPLE_POINT 5, FRACDIV 0/0). If that
 * multiplication is ever widened to 64 bits, this must go back to 52 MHz.
 * Loaded ahead of surface_aggregator via the softdep in
 * /etc/modprobe.d/surface-n1x-ssam.conf. Ports whose clock is not the 26 MHz
 * fallback are left alone, so this does nothing once 8250_mtk learns the
 * real clock.
 */

#include <linux/dmi.h>
#include <linux/acpi.h>
#include <linux/kernel.h>
#include <linux/module.h>
#include <linux/serial_8250.h>
#include <linux/units.h>

#define N1X_UART_FALLBACK_CLK	(26 * HZ_PER_MHZ)
#define N1X_UART_REAL_CLK	(55 * HZ_PER_MHZ)	/* 52 MHz, see above */

/* Exported by 8250_core, declared only in drivers/tty/serial/8250/8250.h. */
struct uart_8250_port *serial8250_get_port(int line);

static int __init n1x_uart_clk_init(void)
{
	struct uart_8250_port *up;
	struct acpi_device *adev;
	unsigned long flags;
	int line, fixed = 0;

	if (!dmi_match(DMI_SYS_VENDOR, "Microsoft Corporation") ||
	    !dmi_match(DMI_PRODUCT_NAME, "Microsoft Surface Laptop Ultra"))
		return -ENODEV;

	for (line = 0; line < CONFIG_SERIAL_8250_NR_UARTS; line++) {
		up = serial8250_get_port(line);
		if (!up->port.dev || up->port.type == PORT_UNKNOWN)
			continue;

		adev = ACPI_COMPANION(up->port.dev);
		if (!adev || !acpi_dev_hid_match(adev, "NVDA0240"))
			continue;

		uart_port_lock_irqsave(&up->port, &flags);
		if (up->port.uartclk == N1X_UART_FALLBACK_CLK) {
			up->port.uartclk = N1X_UART_REAL_CLK;
			fixed++;
		}
		uart_port_unlock_irqrestore(&up->port, flags);

		dev_info(up->port.dev, "N1X UART clock: %u Hz (line %d)\n",
			 up->port.uartclk, line);
	}

	if (!fixed)
		pr_info("n1x_uart_clk: no NVDA0240 port at the %lu Hz fallback clock\n",
			N1X_UART_FALLBACK_CLK);

	return 0;
}

static void __exit n1x_uart_clk_exit(void)
{
	/* Leave the corrected clock in place; reverting it would break the link. */
}

module_init(n1x_uart_clk_init);
module_exit(n1x_uart_clk_exit);

MODULE_DESCRIPTION("NVIDIA N1X UART 52 MHz input clock fix-up for 8250_mtk on ACPI");
MODULE_LICENSE("GPL");
