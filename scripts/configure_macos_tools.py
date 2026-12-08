#!/usr/bin/env python3
"""Configure the installed Mac Lazarus with a project-local IDE profile."""
from pathlib import Path
import argparse
from datetime import datetime
import shutil
import subprocess
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[1]
LAZARUS = Path('/Applications/lazarus')
PROFILE = ROOT / '.toolchain' / 'lazarus-4.4-config'


def configure():
    compiler = Path('/opt/homebrew/bin/fpc')
    debugger = Path(subprocess.check_output(
        ['/usr/bin/xcrun', '--find', 'lldb'], text=True).strip())
    sources = LAZARUS / 'fpc/3.2.2/sources'
    for path in (compiler, debugger, Path('/usr/bin/make'),
                 sources / 'rtl/inc/system.inc', LAZARUS / 'ide',
                 LAZARUS / 'lazarus.app/Contents/MacOS/lazarus'):
        if not path.exists():
            raise SystemExit(f'Missing development tool: {path}')

    PROFILE.mkdir(parents=True, exist_ok=True)
    destination = PROFILE / 'environmentoptions.xml'
    template = destination if destination.exists() else LAZARUS / 'config/environmentoptions.xml'
    tree = ET.parse(template)
    options = tree.getroot().find('EnvironmentOptions')
    if options is None:
        raise SystemExit(f'Invalid Lazarus environment configuration: {template}')
    values = {
        'LazarusDirectory': str(LAZARUS) + '/',
        'CompilerFilename': str(compiler),
        'FPCSourceDirectory': str(sources) + '/',
        'MakeFilename': '/usr/bin/make',
        'TestBuildDirectory': str(PROFILE / 'build') + '/',
        'DebuggerFilename': str(debugger),
    }
    (PROFILE / 'build').mkdir(exist_ok=True)
    for name, value in values.items():
        node = options.find(name)
        if node is None:
            node = ET.SubElement(options, name)
        node.set('Value', value)
    # Lazarus 4.4 migrates this legacy debugger setting into DebuggerOptions.xml.
    backend = options.find('Debugger')
    if backend is None:
        backend = ET.SubElement(options, 'Debugger')
    backend.set('Class', 'TFpLldbDebugger')
    if destination.exists():
        shutil.copy2(destination, destination.with_suffix('.xml.bak'))
    temporary = destination.with_suffix('.xml.tmp')
    tree.write(temporary, encoding='UTF-8', xml_declaration=True)
    temporary.replace(destination)
    print(f'Lazarus profile: {PROFILE}')
    for name, value in values.items():
        print(f'{name}: {value}')
    return values


def install_defaults(values):
    """Run by the user from Finder, outside the restricted agent session."""
    suffix = '.before-tools-fix-' + datetime.now().strftime('%Y%m%d-%H%M%S-%f')
    # Support both the installed lazarus.cfg profile and the macOS fallback
    # profile, used when macOS launches a translocated copy of the app bundle.
    for directory in (LAZARUS / 'config', Path.home() / '.lazarus'):
        directory.mkdir(parents=True, exist_ok=True)
        target = directory / 'environmentoptions.xml'
        if target.exists():
            shutil.copy2(target, str(target) + suffix)
            tree = ET.parse(target)
        else:
            tree = ET.parse(PROFILE / 'environmentoptions.xml')
        options = tree.getroot().find('EnvironmentOptions')
        if options is None:
            raise SystemExit(f'Invalid configuration; backup preserved: {target}')
        for name, value in values.items():
            node = options.find(name)
            if node is None:
                node = ET.SubElement(options, name)
            node.set('Value', value)
        backend = options.find('Debugger')
        if backend is None:
            backend = ET.SubElement(options, 'Debugger')
        backend.set('Class', 'TFpLldbDebugger')
        temporary = target.with_suffix('.xml.tools-fix-tmp')
        tree.write(temporary, encoding='UTF-8', xml_declaration=True)
        temporary.replace(target)
        print(f'Updated normal IDE settings: {target}', flush=True)
    target = LAZARUS / 'lazarus.cfg'
    lines = target.read_text().splitlines() if target.exists() else []
    if target.exists():
        shutil.copy2(target, str(target) + suffix)
    lines = [line for line in lines if not line.strip().startswith(
        ('--pcp=', '--primary-config-path=', '--lazarusdir='))]
    lines.extend(['--pcp=' + str(LAZARUS / 'config'),
                  '--lazarusdir=' + str(LAZARUS)])
    target.write_text('\n'.join(lines) + '\n')
    print('Installed absolute tool paths; previous files have timestamped backups.', flush=True)


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--launch', action='store_true')
    parser.add_argument('--install-defaults', action='store_true',
                        help='Apply the paths to the normal IDE profiles (run from Finder).')
    args = parser.parse_args()
    values = configure()
    if args.install_defaults:
        install_defaults(values)
    if args.launch:
        result = subprocess.run([
            '/usr/bin/open', '-n', str(LAZARUS / 'lazarus.app'), '--args',
            '--pcp=' + str(PROFILE), '--lazarusdir=' + str(LAZARUS),
            str(ROOT / 'app/LocationsBiens.lpi'),
        ])
        if result.returncode:
            raise SystemExit(
                'The tool paths were saved, but macOS refused this IDE launch. '
                'Run Open-Lazarus.command from Finder in your normal desktop session.')
