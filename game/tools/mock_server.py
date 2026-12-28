"""Stand-in for Person 2's fake-mode server (PRD.md, section 9).

Use this only to test the game before the real server is ready.
It is NOT part of the game and is never shipped.

Run:   python game/tools/mock_server.py
Then:  run the game. It talks to http://localhost:8080.

Fake rules:
  Dhanraj: say something with "bridge" in it, after finding the bridge clue -> wins.
           Anything else is a bad move and costs 1 patience.
  Avva:    ask kindly (no deal words) -> wins.
           Deal words like money, pay, deal, price -> bad move, costs 1 patience.
  Voice:   a valid WAV in wav_b64 is treated as "My men will mend your bridge"
           for Dhanraj and "Avva, please help me with the rope." for Avva.
  Replies carry a voice_id; GET /voice/<id> returns a short beep WAV.
"""
import base64
import io
import json
import math
import os
import random
import socket
import struct
import sys
import wave
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

sys.stdout.reconfigure(line_buffering=True)


class DualStackServer(ThreadingHTTPServer):
    """Listen on both ::1 and 127.0.0.1, because localhost may resolve to either."""
    address_family = socket.AF_INET6

    def server_bind(self):
        self.socket.setsockopt(socket.IPPROTO_IPV6, socket.IPV6_V6ONLY, 0)
        super().server_bind()

PORT = int(os.environ.get("MOCK_PORT", "8080"))
PATIENCE = 5
TOTAL_CLUES = 3
RUNS = {}
VOICE_COUNT = 0


def make_wav(seconds=0.4, freq=440.0, rate=16000):
    """A short mono 16-bit WAV, used as a stand-in reply voice."""
    buf = io.BytesIO()
    with wave.open(buf, "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(rate)
        frames = bytearray()
        for i in range(int(seconds * rate)):
            v = int(8000 * math.sin(2 * math.pi * freq * i / rate))
            frames += struct.pack("<h", v)
        w.writeframes(bytes(frames))
    return buf.getvalue()

HINTS = {
    "dhanraj": "He doesn't care what you need. What does he need?",
    "avva": "She isn't selling anything. Just ask her.",
}
LESSON = "He never cared about your hunger. He cared about his carts."
DEAL_WORDS = ["deal", "money", "pay", "buy", "sell", "price", "cost", "trade", "offer", "give you", "rope for"]
KIND_WORDS = ["please", "kind", "ask", "need", "help", "rope", "child", "amma", "avva", "give", "want"]
BEG_WORDS = ["please", "mercy", "hungry", "children", "pity", "beg"]
THREAT_WORDS = ["king", "report", "tell", "guard", "punish", "force"]
FAVOUR_WORDS = ["remember", "father", "favour", "favor", "helped", "carried"]


def new_run(level, lang):
    rid = "".join(random.choice("0123456789abcdef") for _ in range(8))
    RUNS[rid] = {
        "level": level,
        "lang": lang,
        "clues": [],
        "patience": {"dhanraj": PATIENCE, "avva": PATIENCE},
        "tries": {"dhanraj": 0, "avva": 0},
        "bad": {"dhanraj": 0, "avva": 0},
        "streak": {"dhanraj": 0, "avva": 0},
        "retries": 0,
        "won": {"dhanraj": False, "avva": False},
        "best_line": "",
    }
    return rid


def make_reply(run, npc_id, text, line, mood, move, won, good):
    global VOICE_COUNT
    VOICE_COUNT += 1
    p = run["patience"][npc_id]
    lost = p <= 0 and not won
    if lost:
        line = "Enough. I have nothing more to say to you."
        mood = "angry"
    hint = ""
    if run["streak"][npc_id] >= 2 and not won and not lost:
        hint = HINTS[npc_id]
    return {
        "heard": text,
        "reply": line,
        "voice_id": f"v_{VOICE_COUNT}",
        "mood": mood,
        "move": move,
        "good": good,
        "patience": max(0, p),
        "won": won,
        "lost": lost,
        "words_left": -1,
        "hint": hint,
    }


def do_talk(run, npc_id, text, wav_b64=""):
    text = (text or "").strip()
    if wav_b64:
        try:
            raw = base64.b64decode(wav_b64, validate=True)
        except Exception:
            raw = b""
        if len(raw) < 44 or raw[:4] != b"RIFF" or raw[8:12] != b"WAVE":
            return 400, {"error": "could_not_hear", "say": "I didn't catch that. Try again."}
        if npc_id == "avva":
            text = "Avva, please help me with the rope."
        else:
            text = "My men will mend your bridge."
    if not text:
        return 400, {"error": "could_not_hear", "say": "I didn't catch that. Try again."}
    if npc_id not in ("dhanraj", "avva"):
        return 400, {"error": "no_run", "say": "Start the level again."}
    low = text.lower()
    run["tries"][npc_id] += 1

    if npc_id == "dhanraj":
        if "bridge" in low:
            if "bridge" in run["clues"]:
                run["won"]["dhanraj"] = True
                run["streak"]["dhanraj"] = 0
                run["best_line"] = text
                line = "By tomorrow evening? Then bring your sacks."
                return 200, make_reply(run, npc_id, text, line, "happy", "offer_gain", True, True)
            line = "Who told you about my bridge?"
            return 200, make_reply(run, npc_id, text, line, "thinking", "offer_gain", False, True)
        run["bad"]["dhanraj"] += 1
        run["streak"]["dhanraj"] += 1
        run["patience"]["dhanraj"] -= 1
        if any(w in low for w in BEG_WORDS):
            line, move = "Your hunger is not my business.", "beg"
        elif any(w in low for w in THREAT_WORDS):
            line, move = "Do not threaten me in my own village.", "threaten"
        elif any(w in low for w in FAVOUR_WORDS):
            line, move = "I paid you for that. Do not bring it up again.", "old_favour"
        else:
            line, move = "I have no time for this. My carts are waiting.", "other"
        return 200, make_reply(run, npc_id, text, line, "angry", move, False, False)

    # Avva, the flip.
    if any(w in low for w in DEAL_WORDS):
        run["bad"]["avva"] += 1
        run["streak"]["avva"] += 1
        run["patience"]["avva"] -= 1
        line = "Am I a shopkeeper? Keep your deals."
        return 200, make_reply(run, npc_id, text, line, "angry", "offer_gain", False, False)
    if any(w in low for w in KIND_WORDS):
        run["won"]["avva"] = True
        run["streak"]["avva"] = 0
        line = "Take it, child. And eat something before you go."
        return 200, make_reply(run, npc_id, text, line, "happy", "kind_ask", True, True)
    run["bad"]["avva"] += 1
    run["streak"]["avva"] += 1
    run["patience"]["avva"] -= 1
    line = "Speak plainly, child. What do you want?"
    return 200, make_reply(run, npc_id, text, line, "angry", "other", False, False)


def do_finish(run):
    clues = len(run["clues"]) * 10
    t = run["tries"]["dhanraj"]
    tries = 25 if t <= 1 else 18 if t == 2 else 12 if t == 3 else 6
    bad = run["bad"]["dhanraj"] + run["bad"]["avva"]
    clever = max(0, 25 - 5 * bad)
    f = run["tries"]["avva"]
    flip = 20 if f <= 1 else 10 if f == 2 else 5
    retry = -10 * run["retries"]
    score = max(0, clues + tries + clever + flip + retry)
    grade = "S" if score >= 90 else "A" if score >= 75 else "B" if score >= 60 else "C" if score >= 45 else "D"
    return {
        "score": score,
        "grade": grade,
        "parts": {"clues": clues, "tries": tries, "clever": clever, "flip": flip, "retry": retry},
        "best_line": run["best_line"],
        "lesson": LESSON,
    }


class Handler(BaseHTTPRequestHandler):
    def log_message(self, fmt, *args):
        pass

    def send_json(self, code, obj):
        body = json.dumps(obj).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json")
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)

    def read_json(self):
        length = int(self.headers.get("Content-Length", "0"))
        raw = self.rfile.read(length) if length else b"{}"
        try:
            return json.loads(raw.decode("utf-8"))
        except Exception:
            return {}

    def do_GET(self):
        if self.path == "/health":
            self.send_json(200, {"ok": True, "fake": True})
            print("GET /health -> 200")
        elif self.path.startswith("/voice/"):
            vid = self.path[len("/voice/"):]
            if vid in ("", "missing", "404"):
                self.send_json(404, {"error": "not_found", "say": "No such voice."})
                print(f"GET /voice/{vid} -> 404")
                return
            body = make_wav()
            self.send_response(200)
            self.send_header("Content-Type", "audio/wav")
            self.send_header("Content-Length", str(len(body)))
            self.end_headers()
            self.wfile.write(body)
            print(f"GET /voice/{vid} -> 200 ({len(body)} bytes)")
        else:
            self.send_json(404, {"error": "not_found", "say": "Unknown address."})

    def do_POST(self):
        data = self.read_json()
        path = self.path
        if path == "/start":
            rid = new_run(int(data.get("level", 2)), str(data.get("lang", "en")))
            self.send_json(200, {"run_id": rid, "level": data.get("level", 2), "patience": PATIENCE})
            print(f"POST /start -> 200 run={rid}")
            return
        run = RUNS.get(str(data.get("run_id", "")))
        if run is None:
            self.send_json(404, {"error": "no_run", "say": "Start the level again."})
            print(f"POST {path} -> 404 no_run")
            return
        if path == "/clue":
            cid = str(data.get("clue_id", ""))
            if cid and cid not in run["clues"]:
                run["clues"].append(cid)
            self.send_json(200, {"clues": run["clues"], "total": TOTAL_CLUES})
            print(f"POST /clue {cid} -> {run['clues']}")
        elif path == "/talk":
            wav_b64 = str(data.get("wav_b64", ""))
            code, out = do_talk(run, str(data.get("npc_id", "")), str(data.get("text", "")), wav_b64)
            self.send_json(code, out)
            kind = "voice" if wav_b64 else "text"
            print(f"POST /talk {data.get('npc_id')} ({kind}) -> {code} won={out.get('won')} lost={out.get('lost')} patience={out.get('patience')} voice={out.get('voice_id')}")
        elif path == "/retry":
            npc = str(data.get("npc_id", ""))
            if npc in run["patience"]:
                run["patience"][npc] = PATIENCE
                run["streak"][npc] = 0
                run["retries"] += 1
            self.send_json(200, {"patience": PATIENCE})
            print(f"POST /retry {npc} -> patience={PATIENCE}")
        elif path == "/finish":
            out = do_finish(run)
            self.send_json(200, out)
            print(f"POST /finish -> score={out['score']} grade={out['grade']}")
        else:
            self.send_json(404, {"error": "not_found", "say": "Unknown address."})


if __name__ == "__main__":
    server = DualStackServer(("::", PORT), Handler)
    print(f"Mock server (fake mode) on http://localhost:{PORT}")
    print("Press Ctrl+C to stop.")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nStopped.")
