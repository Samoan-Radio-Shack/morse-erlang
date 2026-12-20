# morse-erlang

Converts text to Morse code and back from the command line, and can play it as tones. It's an Erlang port of [morse](https://github.com/Samoan-Radio-Shack/morse), without the GUI, and runs on macOS, Windows and Linux wherever Erlang/OTP is installed.

```
$ _build/default/bin/morse encode "Hello World"
┌─ Input (Text) ────────────────────────────────────────
│  Hello World
├─ Output (Morse) ──────────────────────────────────────
│  .... . .-.. .-.. --- / .-- --- .-. .-.. -..
└────────────────────────────────────────────────────────
```

## Build it

Install [Erlang/OTP](https://www.erlang.org/downloads) and [rebar3](https://rebar3.org) (`brew install erlang rebar3` on macOS). Then, from this folder:

```bash
rebar3 escriptize
```

That builds `_build/default/bin/morse`, an escript that runs anywhere Erlang/OTP is installed.

## Run it

```bash
_build/default/bin/morse encode "Hello World"
_build/default/bin/morse decode ".... . .-.. .-.. --- / .-- --- .-. .-.. -.."
_build/default/bin/morse encode --play "SOS"
_build/default/bin/morse --help
```

On Windows, start it with `escript`: `escript _build\default\bin\morse encode "Hello World"`.

`.` is a dot and `-` a dash, one space separates letters, and ` / ` separates words. It knows A to Z in either case, 0 to 9, and `. , ? ! - / @ ( )`. [SPEC.md](SPEC.md) has every rule, and every error message.

## Sound

`--play` plays a 700 Hz tone at about 20 words a minute, through the system's own player: `afplay` on macOS, PowerShell on Windows, and on Linux the first of `paplay`, `pw-play`, `aplay`, `play` and `ffplay` it finds. With none of those, it prints a warning and skips the sound.

## Tests

```bash
rebar3 eunit
```

They cover the conversion, the WAV it plays and the command line, and CI runs them on macOS, Ubuntu and Windows. None plays sound.

## License

MIT, as [morse](https://github.com/Samoan-Radio-Shack/morse) is. See [LICENSE](LICENSE).
