/*
 * pass_magic.c — write the Rick-III SoC pass indicator.
 *
 * The SoC testbench monitors the top-level AXI write channel for a write
 * to the "magic" physical address 0x1000_0000; wdata[0]==1 makes it print
 * "[TB] Test PASSED".  This program maps that physical page through
 * /dev/mem (STRICT_DEVMEM is turned off in the kernel fragment for the
 * buildroot case) and stores 1 to it.
 *
 * This is the post-fastfetch step of the buildroot boot sequence: the
 * initramfs auto-logs-in on ttyS0, shows fastfetch output on the console,
 * then this program fires the pass write so runSoC reports PASS.
 */
#include <fcntl.h>
#include <stdint.h>
#include <stdio.h>
#include <sys/mman.h>
#include <unistd.h>

#define PASS_PA 0x10000000UL

int main(void)
{
	int fd = open("/dev/mem", O_RDWR | O_SYNC);
	if (fd < 0) {
		perror("pass_magic: open /dev/mem");
		return 1;
	}

	volatile uint32_t *p = (volatile uint32_t *)mmap(NULL, 4096,
		PROT_READ | PROT_WRITE, MAP_SHARED, fd, PASS_PA);
	if (p == MAP_FAILED) {
		perror("pass_magic: mmap");
		close(fd);
		return 1;
	}

	*p = 1;
	printf("pass_magic: wrote 1 to PA 0x%08lx\n", PASS_PA);
	munmap((void *)p, 4096);
	close(fd);
	return 0;
}
