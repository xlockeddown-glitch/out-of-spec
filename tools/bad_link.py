#!/usr/bin/env python3
"""A poor connection between two games on this computer. Not part of the gate.

A guest joins the relay's port instead of the host's. The relay passes every packet on, late, out of
step and now and then not at all, each way on its own. It listens on 127.0.0.1 only.

    python3 tools/bad_link.py --to 24711 --link weak [--listen 24712] [--seed 7] [--secs 600]
    python3 tools/bad_link.py --to 24711 --delay 50 --jitter 60 --loss 3 --gone 30:9,60:15

    --to       the host's port, or a file whose first word is that port (it waits for the file)
    --link     one of the strengths below; --delay, --jitter, --loss, --loss-up and --loss-down change it
    --width    KB a second that fit through each way (0: no limit); what waits longer than WAITS_S is lost
    --loss-up  lost on the way to the host only; --loss-down on the way to the guest only
    --gone     AT:FOR,... nothing passes for FOR seconds, from AT seconds after the first packet
    --say      a file that gets "<relay's port> <its control port>" once it listens

The control port (UDP, 127.0.0.1) takes the same words while a trial runs: "gone 9", "link bad",
"loss-up 20", "stop". It answers "ok". At the end the relay prints what passed.

The strengths are made up. Nobody's line was measured.
"""
import argparse
import heapq
import os
import random
import select
import signal
import socket
import sys
import time

# delay and jitter in ms each way, loss in % each way
LINKS = {
    "none": (0, 0, 0),
    "fair": (25, 15, 0.5),
    "weak": (50, 60, 3),
    "bad": (80, 100, 6),
}
WAITS_S = 0.4
HERE = "127.0.0.1"


class Relay:
    def __init__(self, to, listen=0, seed=7, now=time.monotonic):
        self.to = to
        self.now = now
        self.random = random.Random(seed)
        self.link = dict(zip(("delay", "jitter", "loss-up", "loss-down", "width"), (0.0,) * 5))
        self.door = self._socket(listen)
        self.control = self._socket(0)
        self.far = {}  # guest's address -> the socket the host knows it by
        self.near = {}  # that socket -> the guest's address
        self.late = []
        self.count = 0
        self.gone_until = 0.0
        self.free_at = {"up": 0.0, "down": 0.0}
        self.passed = {"up": [0, 0, 0], "down": [0, 0, 0]}  # packets, bytes, lost
        self.started = 0.0
        self.gaps = []

    @staticmethod
    def _socket(port):
        made = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
        made.setsockopt(socket.SOL_SOCKET, socket.SO_RCVBUF, 1 << 22)
        made.bind((HERE, port))
        made.setblocking(False)
        return made

    def set_link(self, name):
        delay, jitter, loss = LINKS[name]
        self.link.update({"delay": delay, "jitter": jitter, "loss-up": loss, "loss-down": loss})

    def set(self, word, value):
        """A setting by its name on the command line. False if there is no such word."""
        if word == "link" and value in LINKS:
            self.set_link(value)
        elif word == "gone":
            self.gone_until = self.now() + float(value)
        elif word == "loss":
            self.link["loss-up"] = self.link["loss-down"] = float(value)
        elif word in self.link:
            self.link[word] = float(value)
        else:
            return False
        return True

    def take(self, way, packet, send):
        """One packet came: it is lost, or goes out later."""
        now = self.now()
        tally = self.passed[way]
        tally[0] += 1
        tally[1] += len(packet)
        if now < self.gone_until or self.random.random() * 100 < self.link["loss-" + way]:
            tally[2] += 1
            return
        through = now
        if self.link["width"] > 0:
            through = max(now, self.free_at[way])
            if through - now > WAITS_S:
                tally[2] += 1
                return
            through += len(packet) / (self.link["width"] * 1000)
            self.free_at[way] = through
        self.count += 1
        due = through + (self.link["delay"] + self.random.random() * self.link["jitter"]) / 1000
        heapq.heappush(self.late, (due, self.count, send, packet))

    def step(self):
        """Waits a moment, takes what came and passes on what is due. False once told to stop."""
        while self.gaps and self.started and self.now() - self.started >= self.gaps[0][0]:
            self.set("gone", self.gaps.pop(0)[1])
        wait = 0.005
        if self.late:
            wait = min(wait, max(0.0, self.late[0][0] - self.now()))
        ready, _, _ = select.select([self.door, self.control, *self.near], [], [], wait)
        for end in ready:
            if end is self.control:
                if not self._told():
                    return False
                continue
            while True:
                try:
                    packet, sender = end.recvfrom(65536)
                except (BlockingIOError, ConnectionError):
                    break
                if end is self.door:
                    self.started = self.started or self.now()
                    if sender not in self.far:
                        far = self._socket(0)
                        self.far[sender] = far
                        self.near[far] = sender
                    self.take("up", packet, (self.far[sender], (HERE, self.to)))
                else:
                    self.take("down", packet, (self.door, self.near[end]))
        while self.late and self.late[0][0] <= self.now():
            _, _, (way_out, address), packet = heapq.heappop(self.late)
            try:
                way_out.sendto(packet, address)
            except OSError:
                pass  # nobody there: the internet doesn't say either
        return True

    def _told(self):
        text, sender = self.control.recvfrom(256)
        words = text.decode("utf-8", "replace").split()
        if words == ["stop"]:
            self.control.sendto(b"ok", sender)
            return False
        try:
            good = len(words) == 2 and self.set(*words)
        except ValueError:
            good = False
        self.control.sendto(b"ok" if good else b"what?", sender)
        return True

    def close(self):
        for end in (self.door, self.control, *self.near):
            end.close()


def port_in(where, wait_s=120):
    if where.isdigit():
        return int(where)
    by = time.monotonic() + wait_s
    while not os.path.exists(where):
        if time.monotonic() > by:
            sys.exit("bad_link: no port in %s" % where)
        time.sleep(0.05)
    with open(where) as file:
        return int(file.read().split()[0])


def main():
    ask = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ask.add_argument("--to", required=True)
    ask.add_argument("--listen", type=int, default=0)
    ask.add_argument("--link", choices=LINKS, default="none")
    for word in ("delay", "jitter", "loss", "loss-up", "loss-down", "width"):
        ask.add_argument("--" + word, type=float)
    ask.add_argument("--gone", default="")
    ask.add_argument("--seed", type=int, default=7)
    ask.add_argument("--secs", type=float, default=3600)
    ask.add_argument("--say")
    told = ask.parse_args()
    relay = Relay(port_in(told.to), told.listen, told.seed)
    relay.set_link(told.link)
    for word in ("delay", "jitter", "loss", "loss-up", "loss-down", "width"):
        value = getattr(told, word.replace("-", "_"))
        if value is not None:
            relay.set(word, value)
    relay.gaps = sorted(tuple(map(float, gap.split(":"))) for gap in told.gone.split(",") if gap)
    ports = "%d %d" % (relay.door.getsockname()[1], relay.control.getsockname()[1])
    if told.say:
        with open(told.say + ".part", "w") as file:
            file.write(ports)
        os.rename(told.say + ".part", told.say)
    print("BAD LINK: ports %s, %s" % (ports, relay.link), flush=True)
    by = time.monotonic() + told.secs
    signal.signal(signal.SIGTERM, signal.default_int_handler)
    try:
        while time.monotonic() < by and relay.step():
            pass
    except KeyboardInterrupt:
        pass
    for way, (packets, size, lost) in relay.passed.items():
        print("BAD LINK: %s %d packets, %d bytes, %d lost" % (way, packets, size, lost), flush=True)
    relay.close()


if __name__ == "__main__":
    main()
