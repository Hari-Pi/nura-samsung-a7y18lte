#!/bin/sh
# a7y18lte performance settings (docs/KERNEL_PERF.md). Runs as root after boot.
# 1. GPU job and touch I2C interrupts on the big cores instead of CPU 0.
# 2. Transparent huge pages only where a program asks (fewer stalls).
#    Energy-aware scheduling off (see below).
# 3. Turn on the boost CPU levels (little 1482/1586, big 1768/1976 MHz). They are off
#    during boot; if the phone dies within the trial time, the next boot leaves them off.
STATE=/var/lib/a7-perf
TRIAL=$STATE/boost-trial
BOOST=/sys/devices/system/cpu/cpufreq/boost
TRIAL_SECS=600

# clean stop or shutdown: not a crash
if [ "$1" = stop ]; then
	rm -f $TRIAL
	exit 0
fi

for pin in panfrost-job:6 13870000.i2c:7; do
	irq=$(awk -v n="${pin%:*}" '$NF == n { sub(":", "", $1); print $1 }' /proc/interrupts)
	if [ -n "$irq" ] && echo "${pin#*:}" >/proc/irq/$irq/smp_affinity_list; then
		echo "irq $irq (${pin%:*}) on cpu ${pin#*:}"
	else
		echo "irq ${pin%:*} not moved"
	fi
done

echo madvise >/sys/kernel/mm/transparent_hugepage/enabled || echo "huge pages unchanged"

# Energy-aware placement with the estimated power coefficients in the DT cost about
# 2 fps in text scrolling (3 rounds, docs/KERNEL_PERF.md); off until measured values exist.
echo 0 >/proc/sys/kernel/sched_energy_aware 2>/dev/null && echo "energy-aware placement off"

[ -e $BOOST ] || { echo "no boost levels in this kernel"; exit 0; }
mkdir -p $STATE
if [ -e $TRIAL ]; then
	echo "last boost trial did not end cleanly: boost stays off (rm $TRIAL to retry)"
	exit 0
fi
touch $TRIAL
sync
echo 1 >$BOOST || exit 1
echo "boost on"
sleep $TRIAL_SECS
rm -f $TRIAL
echo "boost trial passed"
