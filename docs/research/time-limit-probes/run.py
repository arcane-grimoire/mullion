import subprocess, sys, time
for c in "loop hotjit catch finally recursion regex regex2 native microtask blockedInHost memory".split():
    t=time.time()
    try:
        p=subprocess.run([sys.argv[1],c],capture_output=True,text=True,timeout=20 if c!="memory" else 8)
        print(p.stdout.strip() or f"{c}: exit {p.returncode} {p.stderr[:100]}", flush=True)
    except subprocess.TimeoutExpired:
        print(f"{c}: STILL RUNNING after {time.time()-t:.0f}s, killed", flush=True)
