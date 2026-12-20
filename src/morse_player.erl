%% Plays Morse code as a 700 Hz tone at about 20 words a minute. It writes the
%% tones to a temporary WAV file and plays it with the system's own player:
%% afplay on macOS, PowerShell's SoundPlayer on Windows, and the first of
%% paplay, pw-play, aplay, play or ffplay found on Linux and other systems.
%% A port of org.tauasa.apps.morse.MorsePlayer.
-module(morse_player).

-export([wav_data/1, player_command/3, play/2]).

-define(SAMPLE_RATE, 44100).
-define(DOT_MS, 60).
-define(RAMP_MS, 10).

samples(Ms) -> (?SAMPLE_RATE * Ms) div 1000.

tone(Ms) ->
    Total = samples(Ms),
    Ramp = samples(?RAMP_MS),
    << <<(trunc(0.5 * envelope(I, Total, Ramp) * math:sin(2 * math:pi() * 700 * I / ?SAMPLE_RATE) * 32767)):16/little-signed>>
       || I <- lists:seq(0, Total - 1) >>.

envelope(I, _Total, Ramp) when I < Ramp -> I / Ramp;
envelope(I, Total, Ramp) when I > Total - Ramp -> (Total - I) / Ramp;
envelope(_, _, _) -> 1.0.

silence(Ms) -> <<0:(samples(Ms) * 16)>>.

%% The samples for a Morse string, with gaps between symbols, letters and words.
pcm(Morse) ->
    between(silence(7 * ?DOT_MS),
            [between(silence(3 * ?DOT_MS),
                     [between(silence(?DOT_MS), [symbol(S) || S <- Letter])
                      || Letter <- string:split(morse_converter:trim(Word), " ", all)])
             || Word <- string:split(Morse, " / ", all)]).

symbol($.) -> tone(?DOT_MS);
symbol($-) -> tone(3 * ?DOT_MS);
symbol(_) -> <<>>.

between(Gap, Parts) -> iolist_to_binary(lists:join(Gap, Parts)).

%% A whole WAV file, header and 16-bit mono samples at 44.1 kHz, for a Morse string.
-spec wav_data(string()) -> binary().
wav_data(Morse) ->
    Pcm = pcm(Morse),
    Size = byte_size(Pcm),
    <<"RIFF", (36 + Size):32/little, "WAVEfmt ",
      16:32/little, 1:16/little, 1:16/little,
      ?SAMPLE_RATE:32/little, (?SAMPLE_RATE * 2):32/little, 2:16/little, 16:16/little,
      "data", Size:32/little, Pcm/binary>>.

%% The program and arguments that play a WAV file, or none. Platform is
%% darwin, windows or anything else; Exists says whether a program is on the
%% PATH.
-spec player_command(string(), atom(), fun((string()) -> boolean())) -> {string(), [string()]} | none.
player_command(Path, darwin, _Exists) -> {"afplay", [Path]};
player_command(Path, windows, _Exists) ->
    Quoted = lists:append(lists:join("''", string:split(Path, "'", all))),
    {"powershell", ["-NoProfile", "-NonInteractive", "-Command",
                    "(New-Object System.Media.SoundPlayer '" ++ Quoted ++ "').PlaySync()"]};
player_command(Path, _Other, Exists) ->
    Players = [{"paplay", [Path]}, {"pw-play", [Path]}, {"aplay", ["-q", Path]}, {"play", ["-q", Path]},
               {"ffplay", ["-nodisp", "-autoexit", "-loglevel", "quiet", Path]}],
    case [Command || {Program, _} = Command <- Players, Exists(Program)] of
        [First | _] -> First;
        [] -> none
    end.

platform() ->
    case os:type() of
        {unix, darwin} -> darwin;
        {win32, _} -> windows;
        _ -> other
    end.

temp_dir() ->
    hd([Dir || Dir <- [os:getenv("TMPDIR"), os:getenv("TEMP"), os:getenv("TMP"), "/tmp"], Dir =/= false]).

%% Plays a Morse string and waits until it ends. Returns false, after calling
%% Warn with a warning, when there's no player or it fails.
-spec play(string(), fun((string()) -> any())) -> boolean().
play(Morse, Warn) ->
    Path = filename:join(temp_dir(), "morse-" ++ integer_to_list(erlang:unique_integer([positive])) ++ ".wav"),
    ok = file:write_file(Path, wav_data(Morse)),
    try
        case player_command(Path, platform(), fun(P) -> os:find_executable(P) =/= false end) of
            none ->
                Warn("Warning: No audio player found (tried paplay, pw-play, aplay, play and ffplay). --play will be skipped."),
                false;
            {Program, Args} ->
                case run(Program, Args) of
                    0 -> true;
                    _ ->
                        Warn("Warning: Audio unavailable (" ++ Program ++ " didn't play the tones). --play will be skipped."),
                        false
                end
        end
    after
        file:delete(Path)
    end.

%% Runs a program directly, never through a shell, and gives its exit status.
run(Program, Args) ->
    case os:find_executable(Program) of
        false -> not_found;
        Executable ->
            Port = open_port({spawn_executable, Executable}, [{args, Args}, exit_status, nouse_stdio]),
            receive {Port, {exit_status, Status}} -> Status end
    end.
