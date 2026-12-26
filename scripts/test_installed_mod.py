#!/usr/bin/env python3
"""用 claude plugin 安装联动模组，在真实的终端会话里检查它能否收到切换。

用法：scripts/test_installed_mod.py [模组目录]

每个场景都使用临时主目录，不碰真实设置，不登录，不发消息。
回执只证明会话收到了切换，不证明窗口已经变色。
"""

import fcntl
import json
import os
import pty
import shutil
import signal
import struct
import subprocess
import sys
import tempfile
import termios
import threading
import time
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

PLUGIN = "tintara@tintara"
START_TIMEOUT = 60
SWITCH_TIMEOUT = 10
SHOWN = {"drawn", "pending"}


class Failure(Exception):
    pass


def wait(what, condition, timeout):
    end = time.monotonic() + timeout
    while time.monotonic() < end:
        if condition():
            return
        time.sleep(0.05)
    raise Failure(f"{timeout} 秒内没有等到：{what}")


class Session:
    def __init__(self, home, env, claude, name):
        self.name = name
        self.last_output = None
        self.output = b""
        self.log = home / f"{name}.log"
        main, side = pty.openpty()
        fcntl.ioctl(side, termios.TIOCSWINSZ, struct.pack("HHHH", 30, 100, 0, 0))
        self.process = subprocess.Popen(
            [claude, "--debug-file", str(self.log)],
            cwd=home / name, env=env, stdin=side, stdout=side, stderr=side, start_new_session=True,
        )
        os.close(side)
        self.fd = main
        threading.Thread(target=self._drain, daemon=True).start()

    def _drain(self):
        # 不读走输出，会话会被写满的终端卡住。
        while True:
            try:
                data = os.read(self.fd, 65536)
            except OSError:
                return
            if not data:
                return
            self.output = (self.output + data)[-20000:]
            self.last_output = time.monotonic()

    def is_ready(self):
        if self.process.poll() is not None:
            raise Failure(f"会话 {self.name} 提前退出，退出码 {self.process.returncode}")
        # 模组启动时不写回执，只能等界面画完并安静下来。
        return self.last_output is not None and time.monotonic() - self.last_output > 3

    def stop(self):
        for sig in (signal.SIGTERM, signal.SIGKILL):
            try:
                os.killpg(self.process.pid, sig)
                self.process.wait(5)
                break
            except ProcessLookupError:
                break
            except subprocess.TimeoutExpired:
                continue
        os.close(self.fd)


class Scenario:
    def __init__(self, mod, claude, has_file):
        self.has_file = has_file
        self.title = "打开会话前已有切换文件（文件事件）" if has_file else "打开会话前没有切换文件（轮询）"
        self.mod = mod
        self.claude = claude
        self.home = Path(tempfile.mkdtemp(prefix="tintara-home-")).resolve()
        self.data = self.home / "Library/Application Support/Tintara/claude"
        self.env = {k: v for k, v in os.environ.items() if not k.startswith(("CLAUDE", "ANTHROPIC"))}
        self.env |= {"HOME": str(self.home), "TERM": "xterm-256color", "COLORTERM": "truecolor", "DISABLE_AUTOUPDATER": "1"}
        self.sessions = []
        self.version = 0
        self.lines = []

    def plugin(self, *arguments):
        result = subprocess.run(
            [self.claude, "plugin", *arguments], env=self.env, cwd=self.home, capture_output=True, text=True, timeout=60,
        )
        if result.returncode != 0:
            raise Failure(f"claude plugin {' '.join(arguments)} 失败：{(result.stdout + result.stderr).strip()}")

    def installed(self):
        path = self.home / ".claude/plugins/installed_plugins.json"
        return PLUGIN in json.loads(path.read_text())["plugins"]

    def open(self, *names):
        opened = [Session(self.home, self.env, self.claude, name) for name in names]
        self.sessions += opened
        wait(f"会话 {'、'.join(names)} 启动", lambda: all([s.is_ready() for s in opened]), START_TIMEOUT)

    def put(self, theme, **extra):
        self.version += 1
        self.data.mkdir(parents=True, exist_ok=True)
        temporary = self.data / "intent.tmp"
        temporary.write_text(json.dumps({"format": 1, "version": self.version, "theme": theme, "large": False} | extra))
        temporary.replace(self.data / "intent.json")

    def receipts(self):
        # 会话可能正在写回执，读到半份时等下一轮。
        logs = []
        for path in (self.data / "receipts").glob("*.json"):
            try:
                logs.append(json.loads(path.read_text())["log"])
            except json.JSONDecodeError:
                logs.append([])
        return logs

    def expect(self, label, theme, states, count, **extra):
        self.put(theme, **extra)
        written = time.time() * 1000
        version = self.version
        found = []

        def arrived():
            found[:] = [e for log in self.receipts() for e in log if e.get("version") == version]
            return len(found) >= count

        wait(f"{label}：{count} 个会话的回执", arrived, SWITCH_TIMEOUT)
        actual = [e["state"] for e in found]
        if len(found) != count or not set(actual) <= states:
            raise Failure(f"{label}：应有 {count} 个 {sorted(states)}，实际是 {found}")
        self.lines.append(f"{label}：{', '.join(actual)}，最慢 {max(e['at'] for e in found) - written:.0f} 毫秒")

    def expect_rejected(self, count):
        self.put("not-a-theme")
        wait(
            f"拒绝未知主题：{count} 个会话的回执",
            lambda: sum(log[-1:] != [] and log[-1].get("state") == "rejected" and log[-1].get("reason") == "theme" for log in self.receipts()) == count,
            SWITCH_TIMEOUT,
        )
        self.lines.append("未知主题：已拒绝")

    def run(self):
        (self.home / ".claude").mkdir()
        self.plugin("marketplace", "add", str(self.mod))
        self.plugin("install", PLUGIN)
        if not self.installed():
            raise Failure("安装后的清单里没有联动模组")
        names = ["A", "B", "C"]
        for name in names:
            (self.home / name).mkdir()
        config = self.home / ".claude.json"
        settings = json.loads(config.read_text()) if config.exists() else {}
        trusted = {"hasTrustDialogAccepted": True, "hasCompletedProjectOnboarding": True}
        config.write_text(json.dumps(settings | {
            "hasCompletedOnboarding": True, "theme": "light", "projects": {str(self.home / n): trusted for n in names},
        }))
        if self.has_file:
            self.put("parchment")

        self.open("A", "B")
        if self.receipts():
            raise Failure(f"还没有切换就出现了回执：{self.receipts()}")
        self.expect("切换主题", "sage", SHOWN, 2)
        self.expect("强制深色", "latte", SHOWN, 2, mode="dark")
        self.expect_rejected(2)
        self.expect("恢复", "none", {"cleared"}, 2)
        self.expect("恢复后再切换", "parchment", SHOWN, 2)

        self.open("C")
        if len(self.receipts()) != 2:
            raise Failure("新会话还没有切换就写了回执")
        self.expect("加入新会话后切换", "sage", SHOWN, 3)

        self.plugin("uninstall", PLUGIN)
        self.plugin("marketplace", "remove", "tintara")
        if self.installed():
            raise Failure("卸载后清单里还有联动模组")
        self.lines.append("卸载：清单里已没有联动模组")

    def execute(self):
        error = None
        try:
            self.run()
        except Exception as caught:
            error = caught if isinstance(caught, Failure) else f"{type(caught).__name__}: {caught}"
        finally:
            for session in self.sessions:
                session.stop()
        report = [f"{'失败' if error else '通过'}  {self.title}", *(f"      {line}" for line in self.lines)]
        if error:
            report.append(f"      错误：{error}")
            for session in self.sessions:
                log = session.log.read_text(errors="replace").splitlines() if session.log.exists() else []
                related = [l[:300] for l in log if "tintara" in l.lower() or "[ERROR]" in l][-15:]
                report += [f"      会话 {session.name} 的日志：", *(f"        {l}" for l in related)]
        shutil.rmtree(self.home, ignore_errors=True)
        return error is None, "\n".join(report)


def main():
    default = Path(__file__).resolve().parent.parent / "claude-mod"
    mod = Path(sys.argv[1]).resolve() if len(sys.argv) > 1 else default
    claude = shutil.which("claude")
    if claude is None:
        sys.exit("找不到 claude 命令")
    print(subprocess.run([claude, "--version"], capture_output=True, text=True).stdout.strip(), flush=True)
    scenarios = [Scenario(mod, claude, has_file) for has_file in (False, True)]
    with ThreadPoolExecutor() as pool:
        results = list(pool.map(Scenario.execute, scenarios))
    for _, report in results:
        print(report)
    sys.exit(0 if all(passed for passed, _ in results) else 1)


if __name__ == "__main__":
    main()
