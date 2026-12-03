#!/usr/bin/env python3
"""A single-connection fake debug adapter for tests/tdap.nim, --tcp PORT."""
import argparse
import json
import socket


class Server:
    def __init__(self, rd, wr, options):
        self.rd, self.wr, self.options = rd, wr, options
        self.commands, self.breakpoints = [], {}
        self.path, self.line, self.seq = "", 1, 0

    def send(self, msg):
        self.seq += 1
        msg["seq"] = self.seq
        body = json.dumps(msg).encode()
        self.wr.write(b"Content-Length: %d\r\n\r\n" % len(body) + body)
        self.wr.flush()

    def read(self):
        length = None
        while True:
            line = self.rd.readline()
            if not line:
                return None
            line = line.strip()
            if not line:
                break
            key, _, value = line.decode().partition(":")
            if key.strip().lower() == "content-length":
                length = int(value)
        return json.loads(self.rd.read(length))

    def event(self, event, body=None):
        self.send({"type": "event", "event": event, "body": body or {}})

    def stopped(self, reason):
        self.event("stopped", {"reason": reason, "threadId": 1, "allThreadsStopped": True})

    def serve(self):
        while True:
            msg = self.read()
            if msg is None:
                return
            command, args = msg["command"], msg.get("arguments") or {}
            assert msg["type"] == "request" and "jsonrpc" not in msg
            self.commands.append({"command": command, "arguments": args})
            reply = {"type": "response", "request_seq": msg["seq"],
                     "command": command, "success": True, "body": {}}
            body = reply["body"]
            if command == "initialize":
                body["supportsConfigurationDoneRequest"] = True
            elif command == "attach":
                if self.options.reject_attach:
                    reply.update(success=False, message="Not running")
            elif command == "launch":
                pass
            elif command == "setBreakpoints":
                self.breakpoints[args["source"]["path"]] = args["breakpoints"]
                body["breakpoints"] = [{"verified": True, "line": p["line"]}
                                       for p in args["breakpoints"]]
            elif command == "stackTrace":
                body["stackFrames"] = [
                    {"id": 10, "name": "_process", "source": {"path": self.path},
                     "line": self.line, "column": 1},
                    {"id": 11, "name": "_ready", "source": {"path": self.path},
                     "line": 1, "column": 1}]
            elif command == "scopes":
                body["scopes"] = [{"name": "Locals", "variablesReference": 100},
                                  {"name": "Members", "variablesReference": 101}]
            elif command == "variables":
                body["variables"] = ([{"name": "speed", "value": "200", "type": "float"},
                                      {"name": "dir", "value": "(1, 0)", "type": "Vector2"}]
                                     if args["variablesReference"] == 100 else
                                     [{"name": "hp", "value": "3", "type": "int"}])
            elif command == "continue":
                body["allThreadsContinued"] = True
            elif command in ("configurationDone", "next", "stepIn", "stepOut", "disconnect"):
                pass
            elif command == "fake/commands":
                body["commands"] = self.commands
            elif command == "fake/output":
                self.event("output", {"category": "stdout", "output": "hello\n\r\n"})
                self.event("unknown")
            elif command == "fake/error-format":
                reply.update(success=False, body={"error": {"format": "Format error"}})
            elif command == "fake/error-empty":
                reply.update(success=False)
            elif command == "fake/hang":
                continue
            else:
                reply.update(success=False, message="Unrecognized request: " + command)
            self.send(reply)
            if command == "initialize" and not self.options.late_initialized:
                self.event("initialized")
            elif command in ("attach", "launch") and reply["success"] and self.options.late_initialized:
                self.event("initialized")
            elif command == "configurationDone":
                for path, points in self.breakpoints.items():
                    if points:
                        self.path, self.line = path, points[0]["line"]
                        self.stopped("breakpoint")
                        break
            elif command in ("next", "stepIn", "stepOut"):
                self.event("continued", {"threadId": 1})
                self.line += 1
                self.stopped("step")
            elif command == "continue":
                self.event("continued", {"threadId": 1})
                self.event("terminated")
                self.event("exited", {"exitCode": 0})
            elif command == "disconnect":
                return


def main():
    parser = argparse.ArgumentParser()
    parser.add_argument("--tcp", type=int, required=True)
    parser.add_argument("--late-initialized", action="store_true")
    parser.add_argument("--reject-attach", action="store_true")
    options = parser.parse_args()
    with socket.socket() as listener:
        listener.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
        listener.bind(("127.0.0.1", options.tcp))
        listener.listen(1)
        with listener.accept()[0] as conn:
            conn.setsockopt(socket.IPPROTO_TCP, socket.TCP_NODELAY, 1)
            with conn.makefile("rb") as rd, conn.makefile("wb") as wr:
                try:
                    Server(rd, wr, options).serve()
                except (BrokenPipeError, ConnectionResetError):
                    pass


if __name__ == "__main__":
    main()
