#!/usr/bin/env python3
"""ghOSt Settings: bounded standard-service queries and explicit user actions."""
from datetime import datetime
import fcntl
import hashlib
import json
import math
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time
from urllib.parse import unquote, urlparse

# Shell surfaces and the Settings window, as a multiple of their monitor-proportional size.
SCALES = {'shellScale': (0.75, 1.5), 'settingsZoom': (0.75, 1.5)}

DEFAULTS = {'reducedMotion': False, 'usageTracking': False, 'autoHideBar': False, 'shellScale': 1.0, 'settingsZoom': 1.0,
    'workspaceStyle': 'numbers',
    'multiOutput': {'mode': 'off', 'devices': []},
    'widgets': {
    'network': True, 'bluetooth': True, 'volume': True,
    'brightness': True, 'notifications': True}}

# The rail desktop indicator: the rotating drum of numbers, or one dot per desktop.
WORKSPACE_STYLES = ('numbers', 'pills')
# Multi-device playback uses pulse-protocol modules provided by both
# pipewire-pulse and PulseAudio. Combined is one virtual sink over several
# devices; mirror keeps the current output and copies it with loopbacks.
MULTI_MODES = ('off', 'combined', 'mirror')
MULTI_SINK = 'ghost_multi_output'
MULTI_PREFIX = 'ghost_multi_'
OUTPUT_NAME = re.compile(r'^[A-Za-z0-9_.:-]{1,200}$')
MAX_MULTI_DEVICES = 8

def paths():
    home = Path.home()
    return (Path(os.environ.get('XDG_CONFIG_HOME', home/'.config'))/'ghost/settings.json',
            Path(os.environ.get('XDG_STATE_HOME', home/'.local/state'))/'ghost/usage.json')

def run(argv):
    result = subprocess.run(argv, capture_output=True, text=True, timeout=3)
    if result.returncode:
        raise ValueError(result.stderr.strip()[:240] or 'Service unavailable')
    return result.stdout.strip()

def load(path, default):
    try:
        return json.loads(path.read_text())
    except (OSError, ValueError):
        return json.loads(json.dumps(default))

def save(path, value):
    path.parent.mkdir(parents=True, exist_ok=True)
    temporary = path.with_suffix('.tmp')
    temporary.write_text(json.dumps(value, indent=2)+'\n')
    temporary.chmod(0o600)
    temporary.replace(path)

def preferences():
    data = load(paths()[0], DEFAULTS)
    if not isinstance(data, dict):
        data = {}
    result = json.loads(json.dumps(DEFAULTS))
    for key in ('reducedMotion', 'usageTracking', 'autoHideBar'):
        if type(data.get(key)) is bool:
            result[key] = data[key]
    for key, (low, high) in SCALES.items():
        value = data.get(key)
        if type(value) in (int, float) and low <= value <= high:
            result[key] = round(float(value), 2)
    for key in result['widgets']:
        if isinstance(data.get('widgets'),dict) and type(data['widgets'].get(key)) is bool:
            result['widgets'][key] = data['widgets'][key]
    for key in ('wallpaper', 'profilePicture'):
        if isinstance(data.get(key), str):
            result[key] = data[key]
    if data.get('workspaceStyle') in WORKSPACE_STYLES:
        result['workspaceStyle'] = data['workspaceStyle']
    multi = data.get('multiOutput')
    if isinstance(multi, dict) and multi.get('mode') in MULTI_MODES:
        devices = multi.get('devices')
        if isinstance(devices, list):
            result['multiOutput'] = {
                'mode': multi['mode'],
                'devices': [name for name in dict.fromkeys(devices)
                            if isinstance(name, str) and OUTPUT_NAME.fullmatch(name)
                            and not name.startswith(MULTI_PREFIX)][:MAX_MULTI_DEVICES]
            }
    return result

def setting(key, value):
    data = preferences()
    if key in SCALES:
        try:
            number = round(float(value), 2)
        except ValueError:
            raise ValueError('Expected a number') from None
        low, high = SCALES[key]
        if not low <= number <= high:
            raise ValueError(f'Scale must be between {round(low * 100)}% and {round(high * 100)}%')
        data[key] = number
    elif key in ('reducedMotion', 'usageTracking', 'autoHideBar') or (key.startswith('widgets.') and key[8:] in DEFAULTS['widgets']):
        if value not in ('true', 'false'):
            raise ValueError('Expected true or false')
        if key.startswith('widgets.'):
            data['widgets'][key[8:]] = value == 'true'
        else:
            data[key] = value == 'true'
    elif key == 'workspaceStyle':
        if value not in WORKSPACE_STYLES:
            raise ValueError('Expected ' + ' or '.join(WORKSPACE_STYLES))
        data[key] = value
    else:
        raise ValueError('Unknown setting')
    save(paths()[0], data)

def routing_path():
    return paths()[1].parent/'audio-routing.json'

def routing_state():
    data = load(routing_path(), {'mode': 'off', 'devices': [], 'modules': []})
    if not isinstance(data, dict):
        data = {}
    modules = []
    for entry in data.get('modules', []) if isinstance(data.get('modules'), list) else []:
        if (isinstance(entry, dict) and isinstance(entry.get('id'), str) and entry['id'].isdigit()
                and entry.get('name') in ('module-combine-sink', 'module-loopback')
                and isinstance(entry.get('marker'), str)):
            modules.append({'id': entry['id'], 'name': entry['name'], 'marker': entry['marker']})
    return {'mode': data.get('mode') if data.get('mode') in MULTI_MODES else 'off',
            'devices': data.get('devices') if isinstance(data.get('devices'), list) else [],
            'modules': modules,
            'previousDefault': data.get('previousDefault') if isinstance(data.get('previousDefault'), str) else None}

def save_multi(mode, devices):
    data = preferences()
    data['multiOutput'] = {'mode': mode, 'devices': list(devices)}
    save(paths()[0], data)

def pulse_sinks():
    names = []
    for line in run(['pactl', 'list', 'short', 'sinks']).splitlines():
        fields = line.split('\t')
        if len(fields) >= 2 and OUTPUT_NAME.fullmatch(fields[1]) and not fields[1].startswith(MULTI_PREFIX):
            if fields[1] not in names:
                names.append(fields[1])
    return names

def pulse_modules():
    found = {}
    for line in run(['pactl', 'list', 'short', 'modules']).splitlines():
        fields = line.split('\t', 2)
        if len(fields) >= 2 and fields[0].isdigit() and fields[1].startswith('module-'):
            found[fields[0]] = {'name': fields[1], 'args': fields[2] if len(fields) > 2 else ''}
    return found

def routing_live(state, modules):
    live = []
    for entry in state.get('modules', []):
        module = modules.get(entry['id'])
        if module and module['name'] == entry['name'] and entry['marker'] in module['args']:
            live.append(entry)
    return live

def parse_multi(value):
    if '|' not in value:
        raise ValueError('Expected mode|devices')
    mode, raw = value.split('|', 1)
    if mode not in MULTI_MODES:
        raise ValueError('Expected ' + ', '.join(MULTI_MODES))
    devices = []
    for part in raw.split(','):
        name = part.strip()
        if not name:
            continue
        if not OUTPUT_NAME.fullmatch(name) or name.startswith(MULTI_PREFIX):
            raise ValueError('Invalid output device')
        if name not in devices:
            devices.append(name)
    if len(devices) > MAX_MULTI_DEVICES:
        raise ValueError(f'Choose at most {MAX_MULTI_DEVICES} output devices')
    return mode, devices

def clear_routing(state, current_default):
    modules = pulse_modules()
    for entry in routing_live(state, modules):
        try:
            run(['pactl', 'unload-module', entry['id']])
        except (OSError, ValueError, subprocess.TimeoutExpired):
            pass
    if current_default.startswith(MULTI_PREFIX):
        sinks = pulse_sinks()
        selectable = [name for name in sinks if name != 'easyeffects_sink']
        previous = state.get('previousDefault')
        target = previous if previous in sinks else (selectable[0] if selectable else (sinks[0] if sinks else None))
        if target:
            try:
                run(['pactl', 'set-default-sink', target])
            except (OSError, ValueError, subprocess.TimeoutExpired):
                pass

def multi_output(value):
    mode, devices = parse_multi(value)
    if any(name == 'easyeffects_sink' for name in devices):
        raise ValueError('Choose a playback output device')
    sinks = pulse_sinks()
    selectable = [name for name in sinks if name != 'easyeffects_sink']
    if mode != 'off' and any(name not in selectable for name in devices):
        raise ValueError('Selected output device is unavailable')
    try:
        current = run(['pactl', 'get-default-sink'])
    except (OSError, ValueError, subprocess.TimeoutExpired):
        current = ''
    old = routing_state()
    live_modules = pulse_modules()
    live_entries = routing_live(old, live_modules)
    previous = old.get('previousDefault') if old.get('mode') == 'combined' and old.get('previousDefault') in sinks else None
    if previous is None and current in sinks and not current.startswith(MULTI_PREFIX):
        previous = current
    if previous is None and old.get('previousDefault') in sinks:
        previous = old['previousDefault']
    if previous is None:
        previous = selectable[0] if selectable else None
    primary = None
    if mode == 'mirror':
        if current.startswith(MULTI_PREFIX):
            primary = old.get('previousDefault') if old.get('previousDefault') in sinks else (selectable[0] if selectable else None)
        elif current in sinks:
            primary = current
        else:
            primary = selectable[0] if selectable else None
        if not primary:
            raise ValueError('No output device is available')
        targets = [name for name in devices if name != primary]
        if not targets:
            raise ValueError('Choose at least one other output device')
    elif mode == 'combined':
        targets = []
        if len(devices) < 2:
            raise ValueError('Choose at least two output devices')
    else:
        targets = []
    # Repeating the active choice is a no-op, except that Combined ensures its
    # virtual sink is still the default after another output was selected.
    if (mode != 'off' and old.get('mode') == mode and old.get('devices') == devices
            and len(live_entries) == len(old.get('modules', [])) and live_entries):
        if mode == 'combined' and current != MULTI_SINK:
            if current in sinks and not current.startswith(MULTI_PREFIX):
                old['previousDefault'] = current
            try:
                run(['pactl', 'set-default-sink', MULTI_SINK])
            except (OSError, ValueError, subprocess.TimeoutExpired) as error:
                raise ValueError('Could not select combined output: ' + str(error)[:160]) from None
        old['devices'] = devices
        save(routing_path(), old)
        save_multi(mode, devices)
        return
    clear_routing(old, current)
    if mode == 'off':
        save(routing_path(), {'mode': 'off', 'devices': devices, 'modules': []})
        save_multi('off', devices)
        return
    if mode == 'combined':
        args = (f'sink_name={MULTI_SINK} slaves={",".join(devices)} '
                'sink_properties=device.description=ghOSt-Multi-Output latency_msec=30')
        try:
            ident = run(['pactl', 'load-module', 'module-combine-sink', args])
            if not ident.isdigit():
                raise ValueError('Unexpected module id')
            run(['pactl', 'set-default-sink', MULTI_SINK])
        except (OSError, ValueError, subprocess.TimeoutExpired) as error:
            if 'ident' in locals() and ident.isdigit():
                try:
                    run(['pactl', 'unload-module', ident])
                except (OSError, ValueError, subprocess.TimeoutExpired):
                    pass
            save(routing_path(), {'mode': 'off', 'devices': devices, 'modules': []})
            save_multi('off', devices)
            raise ValueError('Could not create combined output: ' + str(error)[:160]) from None
        entry = {'id': ident, 'name': 'module-combine-sink', 'marker': f'sink_name={MULTI_SINK}'}
        save(routing_path(), {'mode': 'combined', 'devices': devices, 'modules': [entry],
                              'previousDefault': previous})
        save_multi('combined', devices)
        return
    entries = []
    try:
        for target in targets:
            args = (f'source={primary}.monitor sink={target} latency_msec=30 '
                    'sink_dont_move=true source_dont_move=true')
            ident = run(['pactl', 'load-module', 'module-loopback', args])
            if not ident.isdigit():
                raise ValueError('Unexpected module id')
            entries.append({'id': ident, 'name': 'module-loopback', 'marker': f'sink={target}'})
    except (OSError, ValueError, subprocess.TimeoutExpired) as error:
        for entry in entries:
            try:
                run(['pactl', 'unload-module', entry['id']])
            except (OSError, ValueError, subprocess.TimeoutExpired):
                pass
        save(routing_path(), {'mode': 'off', 'devices': devices, 'modules': []})
        save_multi('off', devices)
        raise ValueError('Could not start mirroring: ' + str(error)[:160]) from None
    save(routing_path(), {'mode': 'mirror', 'devices': devices, 'modules': entries})
    save_multi('mirror', devices)

def multi_active():
    state = routing_state()
    if state['mode'] == 'off':
        return False
    try:
        return len(routing_live(state, pulse_modules())) == len(state['modules']) and bool(state['modules'])
    except (OSError, ValueError, subprocess.TimeoutExpired):
        return False

def battery():
    for device in Path('/sys/class/power_supply').glob('*'):
        try:
            if (device/'type').read_text().strip() != 'Battery':
                continue
            def read(name):
                try:
                    return (device/name).read_text().strip()
                except OSError:
                    return None
            return {'percent': int(read('capacity')), 'status': read('status'),
                    'cycles': read('cycle_count')}
        except (OSError, ValueError, TypeError):
            continue
    return None

def usage(record=False):
    path = paths()[1]
    data = load(path, {'days': {}, 'last': None})
    if not isinstance(data,dict) or not isinstance(data.get('days'),dict):
        data = {'days': {}, 'last': None}
    day = datetime.now().astimezone().date().isoformat()
    if record and preferences()['usageTracking']:
        now = time.time()
        previous = data.get('last')
        # No backfill across restarts, sleep or missed samples; count only
        # observed intervals, never an inferred full day's activity.
        elapsed = now-previous if isinstance(previous, (int,float)) else 0
        if 0 < elapsed <= 75 and data.get('day') == day:
            monitors = json.loads(run(['hyprctl', '-j', 'monitors']))
            if any(m.get('dpmsStatus') for m in monitors):
                data['days'][day] = min(86400, data['days'].get(day, 0)+elapsed)
        data.update(last=now, day=day)
        data['days'] = dict(sorted(data['days'].items())[-30:])
        reading = battery()
        if reading:
            samples = data.get('samples', [])
            samples.append({'time': now, 'percent': reading['percent'], 'status': reading['status']})
            data['samples'] = samples[-1440:]
        save(path, data)
    samples = data.get('samples', [])
    return {'seconds': round(data.get('days', {}).get(day, 0)),
            'days': data.get('days', {}), 'samples': samples[-120:]}

def status():
    system = os.uname()
    result = {'host': system.nodename, 'kernel': system.release,
              'preferences': preferences(), 'battery': battery(), 'usage': usage(),
              'brightness': None, 'notifications': None,
              'equalizer': bool(shutil.which('easyeffects')),
              'multiOutput': {'active': multi_active()}}
    try:
        value = run(['brightnessctl', '-m']).split(',')
        if len(value)>3 and value[1] == 'backlight':
            result['brightness'] = {'device': value[0], 'percent': int(value[3].rstrip('%'))}
    except (OSError, ValueError, subprocess.TimeoutExpired):
        pass
    disk = shutil.disk_usage(Path.home())
    result['storage'] = {'used': disk.used, 'total': disk.total, 'free': disk.free}
    return result

def wallpaper_path(value):
    url = urlparse(value)
    if url.scheme not in ('', 'file') or url.netloc not in ('', 'localhost'):
        raise ValueError('Select a local image')
    path = Path(unquote(url.path)).expanduser().resolve()
    if not path.is_file() or path.suffix.lower() not in ('.png','.jpg','.jpeg','.webp','.bmp'):
        raise ValueError('Select PNG, JPEG, WebP or BMP')
    return path

def profile_picture(value):
    """Keep an immutable local copy; never alter or publish the chosen original."""
    path = wallpaper_path(value)
    limit = 16 * 1024 * 1024
    with path.open('rb') as source:
        data = source.read(limit + 1)
    if len(data) > limit:
        raise ValueError('Choose an image smaller than 16 MB')
    signatures = ((b'\x89PNG\r\n\x1a\n', '.png'), (b'\xff\xd8\xff', '.jpg'), (b'BM', '.bmp'))
    suffix = next((suffix for prefix, suffix in signatures if data.startswith(prefix)), None)
    if data[:4] == b'RIFF' and data[8:12] == b'WEBP':
        suffix = '.webp'
    if suffix is None:
        raise ValueError('Select a PNG, JPEG, WebP or BMP image')
    directory = paths()[0].parent / 'profile-pictures'
    directory.mkdir(parents=True, exist_ok=True)
    destination = directory / (hashlib.sha256(data).hexdigest() + suffix)
    if not destination.exists():
        temporary = destination.with_suffix('.tmp')
        with temporary.open('wb') as target:
            target.write(data)
        temporary.chmod(0o600)
        temporary.replace(destination)
    settings = preferences()
    settings['profilePicture'] = destination.as_uri()
    save(paths()[0], settings)
    login_picture(destination)

def login_picture(path):
    """Give the account service a copy: SDDM cannot read a private home folder."""
    try:
        # The account service refuses icons over 1 MB.
        if path.stat().st_size > 1024 * 1024:
            small = path.with_name(path.stem + '-login.jpg')
            if not small.exists():
                run(['magick', str(path), '-auto-orient', '-resize', '512x512^', '-gravity', 'center',
                     '-extent', '512x512', '-quality', '90', str(small)])
            path = small
        call = ['busctl', '--system', '--allow-interactive-authorization=no', 'call', 'org.freedesktop.Accounts']
        user = run(call + ['/org/freedesktop/Accounts', 'org.freedesktop.Accounts', 'FindUserById', 'x', str(os.getuid())]).split('"')[1]
        run(call + [user, 'org.freedesktop.Accounts.User', 'SetIconFile', 's', str(path)])
    except (OSError, IndexError, subprocess.SubprocessError, ValueError):
        raise ValueError('Picture saved; login screen picture not updated') from None

def hostname(value):
    if not re.fullmatch(r'[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?', value):
        raise ValueError('Use 1–63 lowercase letters, numbers or hyphens; no edge hyphens')
    # Existing system authorization is respected; no elevation or password handling.
    run(['hostnamectl', '--no-ask-password', '--static', 'hostname', value])

def action(name, value):
    if name == 'preference':
        key, enabled = value.split('=', 1)
        setting(key, enabled)
    elif name == 'brightness':
        number = float(value)
        if not math.isfinite(number) or not 1 <= number <= 100:
            raise ValueError('Brightness must be 1–100%')
        run(['brightnessctl','set',str(round(number))+'%'])
    elif name == 'wallpaper':
        path = wallpaper_path(value)
        run(['awww','img',str(path)])
        data = preferences()
        data['wallpaper'] = str(path)
        save(paths()[0], data)
    elif name == 'profile-picture':
        profile_picture(value)
    elif name == 'hostname':
        hostname(value)
    elif name == 'audio-multi':
        multi_output(value)
    elif name in ('dnd','notifications'):
        raise ValueError('Use the ghOSt notification controls')
    else:
        raise ValueError('Unknown action')

def main():
    # No argparse: it added half again to the start time of every call.
    operation, name, value = (sys.argv[1:] + ['', '', ''])[:3]
    if operation not in ('status', 'action', 'sample') or len(sys.argv) > 4:
        sys.exit('usage: settings_backend.py status|action|sample [name] [value]')
    try:
        if operation == 'action':
            action(name, value)
        if operation == 'sample':
            usage(record=True)
        print(json.dumps({'ok':True, 'state':status()}))
    except (OSError, ValueError, subprocess.TimeoutExpired) as error:
        print(json.dumps({'ok':False, 'error':str(error)[:240]}))

if __name__ == '__main__':
    # One shell has one backend, but serialize callbacks and atomic state writes.
    directory = paths()[0].parent
    directory.mkdir(parents=True, exist_ok=True)
    with (directory/'settings.lock').open('a') as lock:
        fcntl.flock(lock, fcntl.LOCK_EX)
        main()
