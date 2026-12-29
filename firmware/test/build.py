"""Compiles rules.h to rules.wasm with the clang from the Android NDK, or any clang with WebAssembly.
Run it after every change in rules.h:  python firmware/test/build.py"""
import glob, os, shutil, subprocess, sys
here = os.path.dirname(os.path.abspath(__file__))
sdk = [os.environ.get('ANDROID_HOME', ''), r'D:\ProgramFiles\Andriodstudio\AndriodSDK', os.path.expanduser(r'~\AppData\Local\Android\Sdk')]
found = [f for s in sdk if s for f in sorted(glob.glob(os.path.join(s, 'ndk', '*', 'toolchains', 'llvm', 'prebuilt', '*', 'bin', 'clang++*')), reverse=True) if os.path.basename(f) in ('clang++', 'clang++.exe')]
clang = os.environ.get('CLANG') or (found[0] if found else shutil.which('clang++'))
if not clang: sys.exit('No clang++ found. Install the Android NDK or set CLANG.')
sys.exit(subprocess.call([clang, '--target=wasm32', '-std=c++17', '-Wall', '-Wextra', '-Werror', '-Wno-unused-function', '-O2', '-nostdlib', '-ffreestanding', '-fno-exceptions', '-fvisibility=hidden',
                          '-Wl,--no-entry', '-Wl,--export-dynamic', '-Wl,--strip-all', '-o', os.path.join(here, 'rules.wasm'), os.path.join(here, 'wasm.cpp')]))
