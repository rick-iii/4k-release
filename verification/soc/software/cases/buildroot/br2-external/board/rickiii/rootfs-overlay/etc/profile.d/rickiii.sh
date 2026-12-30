# Rick-III buildroot initramfs login hook (sourced by /etc/profile on the
# auto-login shell): write the pass indicator so the SoC testbench reports
# PASS, then show fastfetch for the console record.
#
# fastfetch runs FIRST: its console output is the pass evidence the testbench
# must capture; pass_magic's mailbox write (PA 0x10000000) STOPS the sim, so
# it fires only AFTER fastfetch has printed.
if [ "$PS1" ]; then
	/usr/bin/fastfetch
	/usr/bin/pass_magic
fi
