#!/usr/bin/env python3
"""Walks the course the way a learner does, and proves every stage of it works.

    python3 check_journey.py        (about three minutes)

check.py passing on the finished code says nothing about a folder that is half
written. This makes that folder: it starts empty, adds the reference files one at a
time in the writing order, grows the build file by the guide's own schedule
(guide/steps.py), and at every source file checks four things:

  1. before the build file is updated, check.py says it has fallen out of step;
  2. once it is updated, the learner's own `cmake --build` succeeds;
  3. the tests that build makes pass, and there are as many as the guide promises;
  4. check.py then passes the build file.

Run it after any change to the reference, the tests, check.py or the schedule.
It works in simulate/, which it creates and removes.
"""
import re, shutil, subprocess, sys
from pathlib import Path
ROOT = Path(__file__).resolve().parent; W = ROOT / 'simulate'
sys.path.insert(0, str(ROOT / 'guide'))
from steps import STEPS, GROWTH
ref = (ROOT / 'reference/CMakeLists.txt').read_text().split('\n')
top = ref[:28]
assert top[-1] == 'endif()' and 'ORDERBOOK_SANITIZE' in '\n'.join(top[-6:])
shutil.rmtree(W, ignore_errors=True); shutil.rmtree(ROOT / '.check/simulate', ignore_errors=True)
(W / 'include/orderbook').mkdir(parents=True); (W / 'src').mkdir()
shutil.copytree(ROOT / 'reference/tests', W / 'tests'); shutil.copytree(ROOT / 'reference/bench', W / 'bench')

def build_file(sources, tests, programs):
    out = list(top)
    if sources:
        out += ['', 'add_library(orderbook_engine STATIC'] + [f'  {s}' for s in sources[:-1]] + [f'  {sources[-1]})',
                'target_include_directories(orderbook_engine PUBLIC include)',
                'target_link_libraries(orderbook_engine PRIVATE orderbook_warnings)']
    if programs:
        out += ['', 'add_executable(orderbook src/main.cpp)', 'target_link_libraries(orderbook PRIVATE orderbook_engine orderbook_warnings)',
                '', 'add_executable(orderbook_bench bench/bench.cpp)', 'target_link_libraries(orderbook_bench PRIVATE orderbook_engine orderbook_warnings)']
    if tests:
        a = next(i for i, l in enumerate(ref) if l.startswith('# Tests:')); b = next(i for i, l in enumerate(ref) if 'add_executable(orderbook_tests' in l)
        out += [''] + ref[a:b + 1] + [f'    {t}' for t in tests[:-1]] + [f'    {tests[-1]})',
                '  target_link_libraries(orderbook_tests PRIVATE', '    orderbook_engine orderbook_warnings Catch2::Catch2WithMain)',
                '  add_test(NAME orderbook_tests COMMAND orderbook_tests)', 'endif()']
    (W / 'CMakeLists.txt').write_text('\n'.join(out) + '\n')

def run(*c, cwd=ROOT):
    return subprocess.run([str(x) for x in c], cwd=cwd, capture_output=True, text=True)

sources, tests, programs, ok = [], [], False, True
build_file(sources, tests, programs)
r = run('cmake', '-S', W, '-B', W / 'build', '-G', 'Ninja'); print('stage 0 configure', r.returncode)
head = run('python3', 'check.py', 'simulate').stdout.split('\n')[0]; print('   ', head.strip()[:70])
for step in STEPS:
    shutil.copy(ROOT / 'reference' / step['file'], W / step['file'])
    row = next((g for g in GROWTH if g.get('after') == step['file']), None)
    if step['file'].endswith('.cpp') and not row:
        print('NO GROWTH ROW FOR', step['file']); ok = False
    if not row:
        continue
    # before updating the build file, the checker must notice it is out of step
    out = run('python3', 'check.py', 'simulate').stdout
    noticed = 'Bring simulate/CMakeLists.txt into step' in out
    text = re.sub(r'<[^>]+>', '', row['add'])
    if step['file'] == 'src/main.cpp':
        programs = True
    else:
        sources.append(step['file'])
    tests += re.findall(r'tests/test_\w+\.cpp', text)
    build_file(sources, tests, programs)
    b = run('cmake', '--build', W / 'build')
    t = run(W / 'build/orderbook_tests').stdout if tests else ''
    m = re.search(r'All tests passed \((\d+) assertions? in (\d+) test cases?\)', t)
    head = run('python3', 'check.py', 'simulate').stdout
    first = head.split('\n')[0].strip()[:62]; build_row = next(l for l in head.split('\n') if 'CMakeLists.txt' in l).strip()
    promised = re.sub(r'<[^>]+>', '', row['then'])
    good = b.returncode == 0 and noticed and '✓' in build_row and (m is not None) and promised.startswith(m.group(2) + ' tests') or (step['file'] == 'src/main.cpp' and b.returncode == 0 and (W / 'build/orderbook').exists() and (W / 'build/orderbook_bench').exists() and '✓' in build_row)
    ok = ok and bool(good)
    print(f"{'ok ' if good else 'BAD'} after {step['file'].split('/')[-1]:16} noticed={noticed} build={b.returncode} tests={m.group(2) if m else '-'} promised='{promised[:28]}' | {build_row[:52]} | {first[:26]}")
final = run('python3', 'check.py', 'simulate'); print(final.stdout.strip().split('\n')[-2:], final.returncode)
def instructions(path):
    return [line for line in path.read_text().split('\n') if line.strip() and not line.strip().startswith('#')]
same = instructions(W / 'CMakeLists.txt') == instructions(ROOT / 'reference/CMakeLists.txt')
print('the finished build file says what the reference says:', same)
ok = ok and same and final.returncode == 0
shutil.rmtree(W, ignore_errors=True); shutil.rmtree(ROOT / '.check/simulate', ignore_errors=True)
print('EVERY STAGE WORKS' if ok else 'A STAGE FAILED: read the lines marked BAD')
sys.exit(0 if ok else 1)
