# uprightlab — Zigbee

Zigbee home automation runs on waddle: a Sonoff Dongle Lite MG21 (EmberZNet), Mosquitto as the MQTT broker, and Zigbee2MQTT, which forms the network on channel 25. The containers are defined in `docker/waddle/docker-compose.yaml`. Zigbee2MQTT's web page is at `http://10.0.10.10:8080` (with WARP connected).

Zigbee2MQTT's data folder (`/home/chris/docker/waddle/zigbee2mqtt` on waddle) holds the network key and the paired devices, so losing it means re-pairing every device.

## Devices

| Name | Device | Purpose |
|------|--------|---------|
| `lab-plug` | Sonoff S60ZBTPG | Feeds the lab's multi-way adapter and monitors the lab's power use |
| `garden-office-heater` | Sonoff S60ZBTPG | Switches the garden office's electric heater |

Both plugs are on firmware 8451 (v2.1.3).

## Device settings

These settings are stored in the plugs themselves, so they survive a power cut. Several can be set but not read back (see below), so this is the record of what is set.

### lab-plug

- Power-on behaviour `on`, so the lab comes back after a power cut.
- No inching, and no minimum-power or minimum-current overload limits, so the plug never switches the lab off by itself.

See docs/shutdown-startup.md for moving the lab off and back onto the plug, e.g. for a firmware update.

### garden-office-heater

- Power-on behaviour `off`, so the heater doesn't come on by itself after a power cut.
- Inching (a failsafe timer) enabled: the heater turns itself off 3599.5 seconds (just under an hour, the maximum) after being turned on, however it was turned on.

The inching setting is:

```json
{"inching_control_set": {"inching_control": "ENABLE", "inching_time": 3599.5, "inching_mode": "OFF"}}
```

To set it again (e.g. after re-pairing), publish that to `zigbee2mqtt/garden-office-heater/set`, or set it under the device's *Exposes* tab in Zigbee2MQTT. It is write-only: the plug cannot report its inching settings, so Zigbee2MQTT only shows what it last sent. The only way to confirm the setting is to watch the plug's behaviour.

## Inching test results

Tested on the heater plug in December 2026, with a 30-second timer:

| Test | Result |
|------|--------|
| Which mode turns the plug off after it is turned on? | `inching_mode: OFF`. The mode names the action at the end of the timer. `ON` does the reverse: the plug turns itself back on after being turned off, which is not a failsafe. |
| Does re-sending "on" restart the timer? | No. To keep the heater running, send "off" then "on", which starts a fresh timer. |
| Does the setting survive a power cut? | Yes. It is stored in the plug, and the plug stays off when power returns. |
| Does the physical button follow the timer? | Yes. Turning the heater on at the plug also turns it off after the timer. |

For remote heating, a controller (e.g. Home Assistant) should send "off" then "on" shortly before the timer runs out, for as long as heat is wanted. If waddle, the controller or the network fails, the heater turns itself off within the hour.
