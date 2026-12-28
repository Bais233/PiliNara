"""Exercise a clean, offline, disposable Android 9 emulator, using the release launcher."""
import os
from pathlib import Path
import re
import struct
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


def label_of(node):
    return (node.get('content-desc') or node.get('text') or '').strip().split('\n')[0]


def require(nodes, *expected):
    labels = {label_of(node) for node in nodes}
    for label in expected:
        assert label in labels, (label, labels)
    print('Verified screen:', *expected, flush=True)


def verify_switch(nodes, label, expected):
    row = next(node for node in nodes if label_of(node) == label)
    toggle = next(node for node in row.iter('node') if node.get('checkable') == 'true')
    assert toggle.get('checked') == str(expected).lower(), label
    print('Verified switch:', label, expected, flush=True)


def tap(nodes, label, x, y):
    # Prefer the app's accessibility bounds. Fallback positions use dp
    # in a 360 x 640 viewport including the Android 9 navigation buttons.
    for node in nodes:
        if label_of(node) == label:
            left, top, right, bottom = map(int, re.findall(r'\d+', node.get('bounds')))
            x, y = (left + right) / 4, (top + bottom) / 4
            break
    print(f'Tap {label} at {x:g}, {y:g} dp', flush=True)
    shell('input', 'tap', str(int(2*x)), str(int(2*y)))


def check_system_keys(name):
    # Android 9 uses three neutral system keys. Sample the center of each
    # third-button area in the emulator framebuffer, excluding app content.
    raw = adb('exec-out', 'screencap')
    width, height, fmt = struct.unpack_from('<III', raw)
    assert fmt in (1, 2) and len(raw) >= width * height * 4
    rgba = memoryview(raw)[-width * height * 4:]
    for button in range(1, 4):
        center = width * button // 4
        radius = width // 14
        values = [rgba[4 * (y * width + x) + 1]
                  for y in range(height * 94 // 100, height * 99 // 100, 2)
                  for x in range(center - radius, center + radius, 2)]
        # White keys on a white window leave only a faint grey shadow.
        assert max(values) - min(values) > 90, (name, button, min(values), max(values))
    print('Verified system navigation contrast:', name, flush=True)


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
    require(home, '首页', '动态', '我的', '设置')
    tap(home, '设置', 320, 551)
    settings = capture('02-settings')
    require(settings, '搜索设置', '外观设置', '音视频设置', '播放器设置', '弹幕设置')
    tap(settings, '外观设置', 155, 183)
    appearance = capture('03-appearance')
    verify_switch(appearance, 'PrismUI 控件', True)
    verify_switch(appearance, '液态玻璃', True)
    tap(appearance, '液态玻璃', 155, 207)
    solid = capture('04-solid-preference')
    verify_switch(solid, '液态玻璃', False)
    back()
    back()
    dock = capture('05-solid-dock')
    tap(dock, '我的', 237, 551)
    mine = capture('06-mine')
    require(mine, '观看记录', '离线缓存', '稍后再看')
    # A cold relaunch also checks preference persistence.
    shell('am', 'force-stop', package)
    launch()
    home = capture('07-relaunch')
    tap(home, '设置', 320, 551)
    time.sleep(1.5)
    tap([], '外观设置', 155, 183)
    verify_switch(capture('07b-persisted'), '液态玻璃', False)
    back()
    tap([], '搜索设置', 155, 112)
    capture('08-settings-search')
    shell('input', 'text', 'PrismUI')
    results = capture('09-search-result')
    verify_switch(results, 'PrismUI 控件', True)
    # Check one real, app-scoped Android launcher shortcut.
    print(shell('am', 'start', '-W', '-a', package+'.SHORTCUT',
                '-d', 'bilibili://download', '-p', package), flush=True)
    require(capture('10-downloads'), '离线缓存', '新建文件夹')
    check_system_keys('light after keyboard')

    # Follow the same touch path a user takes to switch themes, turn Prism
    # off, and find the switch again from the original Android layout.
    shell('am', 'force-stop', package)
    launch()
    tap([], '我的', 231, 551)
    time.sleep(2)
    tap([], '切换至浅色主题', 274, 54)
    time.sleep(1.5)
    tap([], '切换至深色主题', 274, 54)
    mine = capture('11-dark-mine')
    require(mine, '切换至跟随系统主题', '离线缓存')
    tap(mine, '设置', 319, 54)
    dark = capture('12-dark-settings')
    require(dark, '搜索设置', '外观设置')
    tap(dark, '外观设置', 155, 183)
    time.sleep(1.5)
    tap([], '液态玻璃', 155, 207)
    dark = capture('13-dark-appearance')
    check_system_keys('dark settings')
    verify_switch(dark, '液态玻璃', True)
    tap(dark, 'PrismUI 控件', 140, 128)
    capture('14-original-appearance')
    back()
    original = capture('15-original-settings')
    require(original, '隐私设置', '搜索')
    tap(original, '搜索', 160, 100)
    time.sleep(2)
    shell('input', 'text', 'PrismUI')
    original = capture('16-original-search')
    tap(original, 'PrismUI 控件', 145, 125)
    restored = capture('17-prism-restored')
    require(restored, '搜索设置', '外观设置')
    back()
    mine = capture('18-dark-glass-dock')
    check_system_keys('dark after keyboard')
    require(mine, '首页', '我的', '离线缓存')
    tap(mine, '动态', 147, 551)
    capture('19-dynamics')
    print(shell('am', 'start', '-W', '-a', package+'.SHORTCUT',
                '-d', 'bilibili://search', '-p', package), flush=True)
    capture('20-video-search')
finally:
    crashes = adb('logcat', '-d', '-b', 'crash', '-t', '100')
    if package.encode() in crashes:
        print(crashes.decode(errors='replace')[-3800:])
        raise RuntimeError('The Android process crashed')
