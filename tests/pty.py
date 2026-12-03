"""pty.py: runs a command on a pseudo-terminal, for the tests of what only
happens on a terminal (the status block, colours, questions, fzf).

    pty.py --raw STEPS CMD [ARGS...]   run CMD, print everything it wrote
    pty.py --strip < RAW               remove escape codes from RAW

STEPS is a JSON list of [prompt, keys]: once the prompt has appeared, the
keys are typed ("\\r" is Enter, "\\u001b" Esc). The terminal is 120x40 and
answers cursor-position queries (ESC[6n), which fzf and the status block send.
Exits with CMD's status; a command still running after 30 s is killed (124).
"""
import json, os, pty, re, select, signal, struct, sys, time, fcntl, termios


def strip(text):
    text = re.sub(r'\x1b\[[0-9;?<>=$]*[A-Za-z~]|\x1b\][^\x07]*\x07|\x1b[()][A-Z0-9]|\x1b[=>]', '', text)
    return text.replace('\r', '')


def run(steps, cmd):
    pid, fd = pty.fork()
    if pid == 0:
        os.environ['TERM'] = os.environ.get('TERM_FOR_TESTS', 'xterm-256color')
        os.execvp(cmd[0], cmd)
    fcntl.ioctl(fd, termios.TIOCSWINSZ, struct.pack('HHHH', 40, 120, 0, 0))
    out, step, seen, idle = b'', 0, 0, 0
    deadline = time.time() + 30
    while time.time() < deadline:
        ready, _, _ = select.select([fd], [], [], 0.2)
        if ready:
            try:
                data = os.read(fd, 65536)
            except OSError:
                break
            if not data:
                break
            out += data
            idle = 0
            if b'\x1b[6n' in data:
                os.write(fd, b'\x1b[1;1R')
        else:
            idle += 1
        # type the next keys once their prompt is there and output has settled
        if step < len(steps) and idle >= 1:
            pos = out.find(steps[step][0].encode(), seen)
            if pos >= 0:
                seen = pos + len(steps[step][0].encode())
                os.write(fd, steps[step][1].encode())
                step += 1
    else:
        os.kill(pid, signal.SIGKILL)
        os.waitpid(pid, 0)
        sys.stdout.write(out.decode(errors='replace'))
        return 124
    _, status = os.waitpid(pid, 0)
    sys.stdout.write(out.decode(errors='replace'))
    return os.waitstatus_to_exitcode(status)


if __name__ == '__main__':
    if sys.argv[1] == '--strip':
        sys.stdout.write(strip(sys.stdin.read()))
        sys.exit(0)
    sys.exit(run(json.loads(sys.argv[2]), sys.argv[3:]))
