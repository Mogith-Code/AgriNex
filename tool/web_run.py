"""Runs a compiled Flutter test page in headless Chrome and prints its log.

Use it on computers where Windows blocks the normal `flutter test` program:
  cd app
  flutter build web --debug --no-web-resources-cdn -t test/all_tests.dart -o build/webtest
  python ../tool/web_run.py build/webtest
"""
import functools, http.server, os, re, shutil, subprocess, sys, tempfile, threading, time

CHROME = os.environ.get('CHROME', r'C:\Program Files\Google\Chrome\Application\chrome.exe')
DONE = ('All tests passed!', 'Some tests failed.')


def run(folder, limit=150):
    class Quiet(http.server.SimpleHTTPRequestHandler):
        def log_message(self, *a): pass
    server = http.server.ThreadingHTTPServer(('127.0.0.1', 0), functools.partial(Quiet, directory=folder))
    threading.Thread(target=server.serve_forever, daemon=True).start()
    profile = tempfile.mkdtemp()
    chrome = subprocess.Popen([CHROME, '--headless=new', '--disable-gpu', '--no-first-run', '--enable-logging=stderr', '--user-data-dir=' + profile, f'http://127.0.0.1:{server.server_port}/'],
                              stderr=subprocess.PIPE, stdout=subprocess.DEVNULL, text=True, encoding='utf8', errors='replace')
    timer = threading.Timer(limit, chrome.kill)
    timer.start()
    lines = []
    for line in chrome.stderr:
        m = re.search(r'CONSOLE[:(]\d+\)?\] "(.*?)(", source: .*)?$', line.rstrip('\n'))
        lines.append(m.group(1) if m else line.rstrip('\n'))
        if any(d in line for d in DONE): break
    timer.cancel(); chrome.kill(); chrome.wait(); server.shutdown()
    time.sleep(.5)
    shutil.rmtree(profile, ignore_errors=True)
    return lines


if __name__ == '__main__':
    log = run(sys.argv[1])
    for i, l in enumerate(log):
        if '[E]' in l or 'Actual:' in l or 'overflowed by' in l: print(l)
    end = next((l for l in reversed(log) if any(d in l for d in DONE)), 'The tests did not finish.')
    print(end)
    sys.exit(0 if DONE[0] in end else 1)
