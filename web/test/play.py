#!/usr/bin/env python3
"""Opens a test build in Chrome without a window and waits for the game to say how it went.
Usage: play.py <folder with the page> <Chrome> <seconds>"""
import functools, http.server, os, re, shutil, subprocess, sys, tempfile, threading, time
site, chrome, limit = sys.argv[1], sys.argv[2], float(sys.argv[3]); said = []
class Page(http.server.SimpleHTTPRequestHandler):
    def do_POST(self): said.append(self.rfile.read(int(self.headers['Content-Length'])).decode()); print(said[-1], flush=True); self.send_response(200); self.end_headers()
    def log_message(self, *a): pass
index = os.path.join(site, 'index.html'); h = open(index, encoding='utf-8').read()
if '--play=' not in h: open(index, 'w', encoding='utf-8').write(h.replace('const PACKED', "GODOT_CONFIG.args = ['--', '--play=res://scripts/hook.gd'];\nconst PACKED", 1))
server = http.server.ThreadingHTTPServer(('127.0.0.1', 0), functools.partial(Page, directory=site)); threading.Thread(target=server.serve_forever, daemon=True).start()
own = tempfile.mkdtemp()
try:
    more = ['--no-sandbox', '--enable-unsafe-swiftshader'] if sys.platform == 'linux' else ['--use-angle=metal']
    p = subprocess.Popen([chrome, '--headless=new', '--user-data-dir=' + own, '--no-first-run', '--window-size=1000,640', '--enable-logging=stderr', *more, 'http://127.0.0.1:%d/' % server.server_port], stderr=subprocess.PIPE, text=True, errors='replace')
    log = []; threading.Thread(target=lambda: log.extend(p.stderr), daemon=True).start(); end = time.time() + limit
    while time.time() < end and 'done' not in said and p.poll() is None: time.sleep(0.3)
    p.terminate(); p.wait(20)
finally: shutil.rmtree(own, ignore_errors=True)
wrong = [l.strip()[:300] for l in log if 'CONSOLE' in l and re.search(r'ERROR|USER ERROR|Uncaught|RuntimeError', l.split('CONSOLE', 1)[1])]
print('\n'.join(wrong[:20])); bad = 'done' not in said or any(s.startswith('FAIL') for s in said) or bool(wrong)
if 'done' not in said: print('the game did not finish; the last lines of Chrome:\n' + ''.join(log[-15:]))
print('BAD' if bad else 'GOOD'); sys.exit(1 if bad else 0)
