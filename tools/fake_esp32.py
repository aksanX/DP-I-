import math
import socket
import time

HOST = "127.0.0.1"
PORT = 4210
RATE = 50

FLEX_FLAT = 2650
FLEX_BENT = 1500

sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
start = time.monotonic()
count = 0

print("Sending fake ESP32 messages. Press Ctrl+C to stop.")

try:
    while True:
        t = time.monotonic() - start

        bend = (1 - math.cos(t * math.pi / 2)) / 2
        flex = round(FLEX_FLAT + (FLEX_BENT - FLEX_FLAT) * bend)
        button = 1 if t % 6 >= 5 else 0
        message = f"{flex},{button},0.0,0.0,0.0"

        try:
            sock.sendto(message.encode(), (HOST, PORT))
        except ConnectionError:
            pass

        if count % RATE == 0:
            print(message)

        count += 1
        time.sleep(max(0, start + count / RATE - time.monotonic()))
except KeyboardInterrupt:
    print("Stopped.")
