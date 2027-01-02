"""Puts a game that its setup has built on this computer into the iOS app.

Put this file, make-ios.bat and the app without a game (...-engine.ipa) into the game's folder (beside its
.exe), after the game runs on this computer, then start make-ios.bat. It uses the recompiler and the compiler
the folder brought (setup/), and writes ...-game.ipa. Nothing is uploaded.

The result holds code translated from your copy of the game: it is for you only, not to be shared.
"""
import glob
import os
import runpy
import shutil
import struct
import sys
import time
import traceback
import zipfile

ROOT = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else os.path.dirname(os.path.abspath(__file__))
SETUP = os.path.join(ROOT, 'setup')
TOOLS = os.path.join(SETUP, 'kit', 'tools')
IOS_MINIMUM = (16, 4)
PLATFORM_IOS = 2


class Built(Exception):
    """The modules are ready: the importer's remaining steps are for Android."""


def set_ios_platform(path):
    """A library linked for macOS, marked as one for iOS: both use the same arm64 ABI and the same
    /usr/lib/libSystem, and the iOS loader refuses a library that names another platform."""
    with open(path, 'rb') as f:
        data = bytearray(f.read())
    magic, _, _, kind, count = struct.unpack_from('<5I', data)
    if magic != 0xfeedfacf or kind != 6:
        raise ValueError(f'{path}: not a 64-bit Mach-O library')
    version = IOS_MINIMUM[0] << 16 | IOS_MINIMUM[1] << 8
    at, done = 32, False
    for _ in range(count):
        command, size = struct.unpack_from('<II', data, at)
        if command == 0x32:  # LC_BUILD_VERSION: platform, minos, sdk
            struct.pack_into('<III', data, at + 8, PLATFORM_IOS, version, version)
            done = True
        elif command == 0xc:  # LC_LOAD_DYLIB
            name_at = struct.unpack_from('<I', data, at + 8)[0]
            name = bytes(data[at + name_at:at + size]).split(b'\0')[0].decode()
            if name != '/usr/lib/libSystem.B.dylib':
                raise ValueError(f'{path}: needs {name}')
        at += size
    if not done:
        raise ValueError(f'{path}: no build version to change')
    with open(path, 'wb') as f:
        f.write(data)


def build_ios(toolchain, gen, modules, build, folder, jobs):
    """toolchain.py's macOS build on any computer, its libraries then marked for iOS."""
    real_run = toolchain.run

    def run(cmd, env, rsp=None):
        if os.path.basename(cmd[0]) == 'codesign':  # only on a Mac; the app is signed again before installing
            return 0, ''
        return real_run(cmd, env, rsp)

    changed = {'run': run, 'MACOS': True, 'WINDOWS': False,
               'ZIG_TARGET': ['-target', 'aarch64-macos.13.3', '-mcpu=apple_a14'],
               'ZIG_CXXFLAGS': [x for x in toolchain.ZIG_CXXFLAGS if x != '-fPIC'] + ['-fPIC']}
    old = {k: getattr(toolchain, k) for k in changed}
    try:
        for k, v in changed.items():
            setattr(toolchain, k, v)
        toolchain.build_modules_zig(gen, modules, build, folder, jobs)
    finally:
        for k, v in old.items():
            setattr(toolchain, k, v)
    libraries = [os.path.join(build, f'{toolchain.DLL_PREFIX}{m}.dylib') for m in modules]
    for path in libraries:
        set_ios_platform(path)
    return libraries


def find_engine():
    """The app without a game, as an IPA or as the ZIP GitHub gives."""
    for path in glob.glob(os.path.join(ROOT, '*-engine*')):
        if path.lower().endswith('.ipa'):
            return path
    for path in glob.glob(os.path.join(ROOT, '*-engine*.zip')):
        with zipfile.ZipFile(path) as z:
            for name in z.namelist():
                if name.lower().endswith('.ipa') and '/' not in name:
                    z.extract(name, ROOT)
                    return os.path.join(ROOT, name)
    sys.exit(f'The app without a game (...-engine.ipa) is not in {ROOT}')


def make_ipa(engine, libraries, output):
    temporary = output + '.tmp'
    with zipfile.ZipFile(engine) as source, zipfile.ZipFile(temporary, 'w', zipfile.ZIP_DEFLATED) as out:
        app = next(n.split('/')[1] for n in source.namelist() if n.startswith('Payload/') and '.app/' in n)
        for info in source.infolist():
            name = info.filename
            if '/_CodeSignature/' in name or os.path.basename(name).startswith('ssd_aot_'):
                continue
            out.writestr(info, source.read(info), zipfile.ZIP_DEFLATED)  # info keeps the file modes
        for path in libraries:
            info = zipfile.ZipInfo(f'Payload/{app}/{os.path.basename(path)}', time.localtime()[:6])
            info.create_system = 3
            info.external_attr = 0o100755 << 16
            with open(path, 'rb') as f:
                out.writestr(info, f.read(), zipfile.ZIP_DEFLATED)
    os.replace(temporary, output)


def main():
    if not os.path.isdir(TOOLS):
        sys.exit(f'{ROOT} is not a game\'s folder (no setup/kit): put this beside the game\'s .exe')
    engine = find_engine()
    sys.path.insert(0, TOOLS)
    import setup
    import toolchain
    from gameproject import Project

    project = Project(setup.GAME)
    title = project.installed_title(os.path.join(ROOT, 'fs'))
    if not title:
        sys.exit('The game is not built on this computer yet: start its .exe, build it from your own dump and play it once.')
    print(f'{project.name} {title}', flush=True)
    platform = 'windows' if toolchain.WINDOWS else 'macos' if toolchain.MACOS else 'linux'
    folder = setup.pc_toolchain(os.path.join(SETUP, 'downloads'), platform)
    jobs = setup.compile_jobs({})
    exe = os.path.join(ROOT, project.id + setup.EXE_SUFFIX)
    work = os.path.join(SETUP, 'work-ios')
    libraries = []

    def build_modules(gen, modules, build, toolchain_dir, jobs=4, defines=(), android=False):
        libraries.extend(build_ios(toolchain, gen, modules, build, toolchain_dir, jobs))
        raise Built

    toolchain.build_modules = build_modules
    # the importer's own steps for a build from the installed game: check it, write its modules, recompile
    sys.argv = ['install-game.py', '--project', setup.GAME, '--bin', ROOT, '--exe', exe, '--work', work,
                '--out', ROOT, '--jobs', jobs, '--android', folder, '--android-only']
    print('translating the game for iOS (several minutes; "Android" below is the importer\'s own wording)', flush=True)
    try:
        runpy.run_path(os.path.join(TOOLS, 'install-game.py'), run_name='__main__')
    except Built:
        pass
    if not libraries:
        sys.exit('no modules were built (see above)')
    output = os.path.join(ROOT, os.path.basename(engine).split('-engine')[0] + '-game.ipa')
    make_ipa(engine, libraries, output)
    shutil.rmtree(work, ignore_errors=True)
    print(f'\nDONE: {output} ({os.path.getsize(output) / 2**20:,.0f} MB, {len(libraries)} modules)')
    print(f'1. Sign and install it as you did with {os.path.basename(engine)}.')
    print(f'2. Copy the folder {os.path.join(ROOT, "fs")} into the app\'s files on the iPhone.')


if __name__ == '__main__':
    log = os.path.join(ROOT, 'make-ios.log')

    class Tee:
        def __init__(self, stream, file):
            self.stream, self.file = stream, file

        def write(self, text):
            self.stream.write(text)
            self.file.write(text)
            self.file.flush()

        def flush(self):
            self.stream.flush()

        def __getattr__(self, name):
            return getattr(self.stream, name)

    try:
        handle = open(log, 'w', encoding='utf-8')
    except OSError:
        handle = open(os.devnull, 'w')
    sys.stdout, sys.stderr = Tee(sys.stdout, handle), Tee(sys.stderr, handle)
    try:
        main()
    except SystemExit as e:
        if e.code not in (None, 0):
            print(f'\nFAILED: {e.code}\nSend make-ios.log from this folder.')
            sys.exit(1)
    except Exception:
        traceback.print_exc()
        print('\nFAILED. Send make-ios.log from this folder.')
        sys.exit(1)
