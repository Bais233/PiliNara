"""Exercise a clean, offline, disposable Android 9 emulator, using the release launcher."""
import os
from pathlib import Path
import re
import subprocess
import time
import xml.etree.ElementTree as ET

package = 'com.example.pilinara.prism'
activity = package + '/com.example.pilinara.MainActivity'
out = Path('android-checks')
out.mkdir(exist_ok=True)
assert os.environ['ANDROID_SERIAL'] == 'emulator-5554'


def adb(*args, timeout=25):
    return subprocess.check_output(['adb', *args], timeout=timeout)


def shell(*args):
    return adb('shell', *args).decode().strip()


def capture(name):
    time.sleep(1.6)
    (out / f'{name}.png').write_bytes(adb('exec-out', 'screencap', '-p'))
    focus = shell('dumpsys', 'window', 'windows')
    current = next((line.strip() for line in focus.splitlines() if 'mCurrentFocus=' in line), '')
    print(name, current, flush=True)
    assert package in current and shell('pidof', package), current
    target = f'/sdcard/{name}.xml'
    try:
        adb('shell', 'uiautomator', 'dump', target, timeout=15)
        xml = adb('exec-out', 'cat', target)
        nodes = list(ET.fromstring(xml).iter('node'))
        (out / f'{name}.xml').write_bytes(xml)
        return [n for n in nodes if n.get('package') == package]
    except (ET.ParseError, subprocess.SubprocessError):
        # Flutter semantics can be absent when no accessibility service is
        # attached. Retain the screenshots for inspection in either case.
        return []


def tap(nodes, label, x, y):
    # Fallback is in dp for the 360 x 720 emulator, including system bars.
    for node in nodes:
        if label in (node.get('text'), node.get('content-desc')):
            left, top, right, bottom = map(int, re.findall(r'\d+', node.get('bounds')))
            x, y = (left + right) / 4, (top + bottom) / 4
            break
    print(f'Tap {label} at {x:g}, {y:g} dp', flush=True)
    shell('input', 'tap', str(int(2*x)), str(int(2*y)))


def back():
    shell('input', 'keyevent', 'KEYCODE_BACK')
    time.sleep(1)


def launch():
    result = shell('am', 'start', '-W', '-a', 'android.intent.action.MAIN',
                   '-c', 'android.intent.category.LAUNCHER', '-n', activity)
    print(result, flush=True)
    assert 'Status: ok' in result
    time.sleep(9)


assert shell('getprop', 'ro.kernel.qemu') == '1'
assert shell('getprop', 'ro.build.version.sdk') == '28'
try:
    launch()
    home = capture('01-home')
    tap(home, '设置', 320, 631)
    settings = capture('02-settings')
    tap(settings, '外观设置', 155, 183)
    appearance = capture('03-appearance')
    tap(appearance, '液态玻璃', 155, 207)
    capture('04-solid-preference')
    back()
    back()
    capture('05-solid-dock')
    tap([], '我的', 237, 631)
    capture('06-mine')
    # A cold relaunch also checks preference persistence.
    shell('am', 'force-stop', package)
    launch()
    home = capture('07-relaunch')
    tap(home, '设置', 320, 631)
    time.sleep(1.5)
    tap([], '搜索设置', 155, 112)
    capture('08-settings-search')
    shell('input', 'text', 'PrismUI')
    capture('09-search-result')
    # Check one real, app-scoped Android launcher shortcut.
    print(shell('am', 'start', '-W', '-a', package+'.SHORTCUT',
                '-d', 'bilibili://download', '-p', package), flush=True)
    capture('10-downloads')
finally:
    crashes = adb('logcat', '-d', '-b', 'crash', '-t', '100')
    if package.encode() in crashes:
        print(crashes.decode(errors='replace')[-3800:])
        raise RuntimeError('The Android process crashed')
