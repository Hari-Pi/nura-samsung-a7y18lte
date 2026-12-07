#!/usr/bin/env python3
# a7y18lte: hold every CPU cluster at its top clock while the screen is being
# touched or the power/volume keys are used, and release HOLD seconds after the
# last event. Idle power is unchanged.
# Why: schedutil leaves scrolling at about 25 fps; with the floors raised it
# reaches 63-77 fps. Runs as root.
# usage: a7-touch-boost.py [HOLD_SECONDS]
import fcntl, glob, os, select, signal, sys

HOLD = float(sys.argv[1]) if len(sys.argv) > 1 else 3.0
POLICIES = glob.glob('/sys/devices/system/cpu/cpufreq/policy*')
ABS_MT_POSITION_X = 0x35
KEY_POWER = 116


def read(path):
    with open(path) as f:
        return f.read().strip()


def has_bit(fd, request, size, bit):
    bits = bytearray(size)
    try:
        fcntl.ioctl(fd, request, bits)
    except OSError:
        return False
    return bool(bits[bit // 8] >> (bit % 8) & 1)


def inputs():
    """The touchscreen, and the key device that has the power button."""
    for dev in glob.glob('/dev/input/event*'):
        fd = os.open(dev, os.O_RDONLY | os.O_NONBLOCK)
        if (has_bit(fd, 0x80084523, 8, ABS_MT_POSITION_X)  # EVIOCGBIT(EV_ABS)
                or has_bit(fd, 0x80604521, 96, KEY_POWER)):  # EVIOCGBIT(EV_KEY)
            yield fd, dev
        else:
            os.close(fd)


def boost(on):
    for p in POLICIES:
        value = read(p + ('/cpuinfo_max_freq' if on else '/cpuinfo_min_freq'))
        try:
            with open(p + '/scaling_min_freq', 'w') as f:
                f.write(value)
        except OSError as e:
            print(f'{p}: {e}', flush=True)


def main():
    devs = dict(inputs())
    if not devs:
        sys.exit('no touchscreen or power key found')
    print(f'touch boost on {list(devs.values())}, hold {HOLD}s', flush=True)
    signal.signal(signal.SIGTERM, lambda *_: sys.exit(0))
    boosted = False
    count = 0
    try:
        while True:
            ready, _, _ = select.select(list(devs), [], [], HOLD if boosted else None)
            if not ready:
                boost(False)
                boosted = False
                print(f'released (boost #{count})', flush=True)
                continue
            for fd in ready:
                while True:
                    try:
                        if not os.read(fd, 4096):
                            break
                    except BlockingIOError:
                        break
            if not boosted:
                boost(True)
                boosted = True
                count += 1
    finally:
        boost(False)


main()
