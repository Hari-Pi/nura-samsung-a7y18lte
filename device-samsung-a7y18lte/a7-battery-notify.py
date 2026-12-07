#!/usr/bin/env python3
# a7y18lte: the fuel gauge raises no event when the cable is plugged or pulled,
# so UPower (and the shell's icon) only noticed at its next 30 s poll. Read the
# status once a second and send a "change" uevent when it differs.
import time

PSY = '/sys/class/power_supply/s2mu005-fuel-gauge'
last = None
while True:
    try:
        with open(PSY + '/status') as f:
            status = f.read().strip()
        if last is not None and status != last:
            with open(PSY + '/uevent', 'w') as f:
                f.write('change')
            print(f'{last} -> {status}', flush=True)
        last = status
    except OSError as e:
        print(e, flush=True)
    time.sleep(1)
