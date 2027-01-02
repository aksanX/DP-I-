# ESP32 → Godot protocol

How the BLITZ29 input device talks to the game. The firmware is in
[`firmware/blitz29_input/blitz29_input.ino`](../firmware/blitz29_input/blitz29_input.ino), and the game
side is in [`autoload/input_manager.gd`](../autoload/input_manager.gd).

If you change anything on this page, change the firmware, `InputManager` and
`tools/fake_esp32.py` at the same time, and tell the team.

## Connection

| Item | Value |
|---|---|
| Wi-Fi | The ESP32 creates its own open network called **`BLITZ29`**. The laptop joins it. No router needed. |
| ESP32 address | `192.168.4.1` (the ESP32 default) |
| Transport | UDP, text messages |
| Direction | ESP32 → Godot only |
| Sent to | Broadcast `192.168.4.255`, port **`4210`**, so nobody needs the laptop's IP address |
| Rate | 50 messages a second (one every 20 ms) |
| Disconnected | No message for **0.5 s** |

## Message

One line of plain text, five values separated by commas:

```
flex,button,yaw,pitch,roll
```

Example: `2650,1,0.0,0.0,0.0`

| # | Field | Type | Range | Meaning |
|---|---|---|---|---|
| 1 | `flex` | int | 0–4095 | Flex sensor reading on GPIO34, the average of 8 reads. Higher = flatter. |
| 2 | `button` | int | 0 or 1 | BOOT button on GPIO0. `1` = pressed. |
| 3 | `yaw` | float | — | From the MPU (not wired yet, always `0.0`) |
| 4 | `pitch` | float | — | From the MPU (not wired yet, always `0.0`) |
| 5 | `roll` | float | — | From the MPU (not wired yet, always `0.0`) |

The game ignores any message that doesn't have exactly five values.

## What the game does with it

`InputManager` (an autoload) reads the messages every physics frame and gives the
rest of the game three values:

| Name | Range | Comes from |
|---|---|---|
| `InputManager.throttle` | −1 (reverse) to 1 (forward) | Keyboard W/S first. If neither is pressed and the ESP32 is connected: the larger of the flex throttle and the button (pressed = full throttle). |
| `InputManager.steer` | −1 (right) to 1 (left) | Keyboard A/D first. If neither is pressed and the ESP32 is connected: `roll`. |
| `InputManager.brake` | 0 to 1 | Keyboard only (Space) |
| `InputManager.connected` | true / false | `true` while messages arrive; `false` after 0.5 s without one |

It also keeps the last raw values in `InputManager.flex`, `button`, `yaw`, `pitch`
and `roll`, for debug screens such as `tests/input_test.tscn`.

### Flex → throttle

| Flex reading | Throttle |
|---|---|
| `FLEX_FLAT` = 2650 or above (flat) | 0 |
| in between | grows in a straight line |
| `FLEX_BENT` = 1500 or below (fully bent) | 1 |

Throttle under 0.1 counts as 0, so a sensor that is nearly flat doesn't creep the car
forward. `FLEX_FLAT` and `FLEX_BENT` are at the top of `input_manager.gd`. Update them
from the measured readings in `docs/sensor-readings.md`.

The device has no brake. So while the ESP32 is connected, a straight sensor slows the car down firmly
(`DEVICE_SLOWDOWN` in `scripts/car.gd`). Straighten your finger before a corner.

### Roll → steering

| Roll | Steering |
|---|---|
| less than `STEER_START` = 6° | 0, drive straight |
| in between | grows in a straight line |
| `STEER_FULL` = 30° or more | fully turned |

`roll` is positive when the device is tilted to the right. If the real board gives the opposite
sign, change `TILT_RIGHT` at the top of `input_manager.gd` to `-1.0`. While the firmware still
sends `0.0`, only the keyboard steers.

### After the race

The end screen has buttons (Race again, Main menu, Quit), so the device works there as in every menu.
The buttons come 2.4 seconds after the finish, and a button that is still held from driving is ignored
until it is released.

### Menus

While a menu button has focus and the ESP32 is connected, `InputManager` turns the
device into the same actions as the arrow keys and Enter (`ui_down`, `ui_up`,
`ui_accept`). Any Godot menu works with it, without changes to that menu's code.

| Device | Menu action |
|---|---|
| Bend the flex sensor (throttle above 0.6), then straighten it (below 0.3) | One step down (`ui_down`) |
| Press and release the button | Select (`ui_accept`) |
| Tilt forward / back more than 20° (pitch, once the MPU works) | Down / up, repeating every 0.4 s while held |

A button or bend that is already held when a menu opens is ignored until it is
released, so holding the gas while a race ends doesn't pick something by accident.
Nothing is sent while driving, because no menu button has focus then. To make
the bend work in a menu, let the last button wrap around to the first (the start
menu does this).

### Keyboard (developers only)

The keyboard always works, with or without the ESP32.

| Action | Keys |
|---|---|
| `accelerate` | W, Up |
| `reverse` | S, Down |
| `steer_left` | A, Left |
| `steer_right` | D, Right |
| `brake` | Space |

## ESP32 pins

| Pin | Used for |
|---|---|
| GPIO0 | BOOT button (input with pull-up, pressed = LOW → sent as `1`) |
| GPIO2 | On-board blue LED: on while a laptop is joined to the `BLITZ29` Wi-Fi |
| GPIO34 | Flex sensor (analog). Only GPIO32–39 read analog while Wi-Fi is on. |
| GPIO21 / GPIO22 | MPU SDA / SCL (planned) |

Flex sensor circuit: `3V3 → flex sensor → GPIO34 → 47 kΩ → GND`.

## Testing without the board

1. Run the game (or `tests/input_test.tscn`).
2. Run `python tools/fake_esp32.py`.

The script sends the same message format to `127.0.0.1:4210`, 50 times a second.
The flex value bends slowly from flat to fully bent and back every 4 seconds, and
the button is pressed for 1 second out of every 6. Note that in a menu this moves
the highlight and picks a button by itself.

Run `python tools/fake_esp32.py idle` to keep the sensor flat and the button up:
the game shows "connected" and nothing moves. Stop it with Ctrl+C; the game
should show disconnected 0.5 s later.

## Checking the real board

- Open the Arduino Serial Monitor at **115200 baud**. It prints "Wi-Fi BLITZ29 is
  ready", then one message a second (every 50th message).
- Join the `BLITZ29` Wi-Fi on the laptop. The blue LED turns on.
- Port 4210 can be used by only one program at a time. If Godot reports
  "Could not listen on port 4210", close the other copy of the game.
