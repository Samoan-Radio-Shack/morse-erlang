%% The tests: the Java version's MorseConverterTest cases and more, the WAV's
%% format and timing, which player each system gets, and the command line's
%% output, errors and exit codes. None plays sound.
-module(morse_tests).

-include_lib("eunit/include/eunit.hrl").

-define(enc(T), morse_converter:encode(T)).
-define(dec(M), morse_converter:decode(M)).

%% The cases from the Java version's MorseConverterTest.
java_cases_test_() ->
    [?_assertEqual({ok, ".-"}, ?enc("A")),
     ?_assertEqual({ok, "... --- ..."}, ?enc("SOS")),
     ?_assertEqual({ok, ".... .. / - .... . .-. ."}, ?enc("HI THERE")),
     ?_assertEqual({ok, ".-"}, ?enc("a")),
     ?_assertEqual({ok, ".---- ..--- ...--"}, ?enc("123")),
     ?_assertEqual({ok, ".-.-.-"}, ?enc(".")),
     ?_assertEqual({error, "Unsupported character: '#' (position 1 in word \"#WORLD\")."}, ?enc("Hello #World")),
     ?_assertEqual({error, "Input text must not be empty."}, ?enc("   ")),
     ?_assertEqual({ok, "A"}, ?dec(".-")),
     ?_assertEqual({ok, "SOS"}, ?dec("... --- ...")),
     ?_assertEqual({ok, "HI THERE"}, ?dec(".... .. / - .... . .-. .")),
     ?_assertEqual({ok, "123"}, ?dec(".---- ..--- ...--")),
     ?_assertEqual({error, "Unknown Morse sequence: '..---.'."}, ?dec("..---.")),
     ?_assertEqual({error, "Input Morse code must not be empty."}, ?dec("")),
     ?_assertEqual({ok, "HELLO WORLD"}, begin {ok, M} = ?enc("HELLO WORLD"), ?dec(M) end),
     ?_assertEqual({ok, "MEETING AT 3PM"}, begin {ok, M} = ?enc("MEETING AT 3PM"), ?dec(M) end)].

more_converter_test_() ->
    Map = morse_converter:encode_map(),
    [?_assertEqual({ok, "- .-- --- / .-- --- .-. -.. ..."}, ?enc("  two\t\n words  ")),
     ?_assertEqual({ok, "SOS I"}, ?dec("  ...   ---   ...  /  ..  ")),
     ?_assertEqual({error, "Unsupported character: 'Ñ' (position 1 in word \"Ñ\")."}, ?enc("ñ")),
     ?_assertEqual(45, map_size(Map)),
     ?_assertEqual(45, length(lists:usort(maps:values(Map))))]
    ++ [?_assertEqual({ok, Character}, ?dec(Code)) || {Character, Code} <- maps:to_list(Map)].

%% 44.1 kHz, 16-bit mono: 2 bytes a sample.
bytes(Ms) -> (44100 * Ms) div 1000 * 2.

data_length(<<"RIFF", RiffSize:32/little, "WAVEfmt ", 16:32/little, 1:16/little, 1:16/little,
              44100:32/little, 88200:32/little, 2:16/little, 16:16/little, "data", Size:32/little,
              Pcm/binary>>) when byte_size(Pcm) =:= Size, RiffSize =:= 36 + Size ->
    Size.

player_test_() ->
    <<_:44/binary, Dot/binary>> = morse_player:wav_data("."),
    Samples = [S || <<S:16/little-signed>> <= Dot],
    Peak = lists:max([abs(S) || S <- Samples]),
    DotBytes = bytes(60),
    GapBytes = bytes(180),
    <<_:44/binary, _:DotBytes/binary, Gap:GapBytes/binary, _/binary>> = morse_player:wav_data(". ."),
    [?_assertEqual(bytes(60), data_length(morse_player:wav_data("."))),
     ?_assertEqual(bytes(180), data_length(morse_player:wav_data("-"))),
     ?_assertEqual(3 * bytes(60), data_length(morse_player:wav_data(".."))),
     ?_assertEqual(2 * bytes(60) + bytes(180), data_length(morse_player:wav_data(". ."))),
     ?_assertEqual(2 * bytes(60) + bytes(420), data_length(morse_player:wav_data(". / ."))),
     ?_assertEqual(0, hd(Samples)),
     ?_assert(Peak > 16000 andalso Peak =< 16384),
     ?_assertEqual(<<0:(bytes(180) * 8)>>, Gap),
     ?_assertEqual({"afplay", ["x.wav"]}, morse_player:player_command("x.wav", darwin, fun(_) -> false end)),
     ?_assertEqual({"powershell", ["-NoProfile", "-NonInteractive", "-Command",
                                   "(New-Object System.Media.SoundPlayer 'C:\\it''s.wav').PlaySync()"]},
                   morse_player:player_command("C:\\it's.wav", windows, fun(_) -> false end)),
     ?_assertEqual({"aplay", ["-q", "x.wav"]},
                   morse_player:player_command("x.wav", linux, fun(P) -> lists:member(P, ["aplay", "ffplay"]) end)),
     ?_assertEqual(none, morse_player:player_command("x.wav", linux, fun(_) -> false end))].

cli_test_() ->
    Run = fun morse_cli:run/1,
    Fails = fun(Args, Message) -> ?_assertEqual(#{exit => 1, out => "", err => "ERROR: " ++ Message ++ "\n", play => none}, Run(Args)) end,
    [?_assertEqual(#{exit => 0, err => "", play => none,
                     out => "┌─ Input (Text) ────────────────────────────────────────\n"
                            "│  Hello World\n"
                            "├─ Output (Morse) ──────────────────────────────────────\n"
                            "│  .... . .-.. .-.. --- / .-- --- .-. .-.. -..\n"
                            "└────────────────────────────────────────────────────────\n"},
                   Run(["encode", "Hello", "World"])),
     ?_assertEqual(#{exit => 0, err => "", play => "-- --- .-. ... .",
                     out => "┌─ Input (Morse) ───────────────────────────────────────\n"
                            "│  -- --- .-. ... .\n"
                            "├─ Output (Text) ───────────────────────────────────────\n"
                            "│  MORSE\n"
                            "└────────────────────────────────────────────────────────\n"
                            "\n♪ Playing Morse tones...\n"},
                   Run(["DECODE", "-- --- .-. ... .", "--play"])),
     ?_assertEqual("... --- ...", maps:get(play, Run(["encode", "--play", "sos"]))),
     Fails(["decode", "..---."], "Unknown Morse sequence: '..---.'."),
     Fails(["encode", "ab#"], "Unsupported character: '#' (position 3 in word \"AB#\")."),
     Fails(["translate", "x"], "Unknown command: 'translate'. Expected 'encode' or 'decode'."),
     Fails(["gui"], "morse-erlang has no GUI. Use 'encode' or 'decode'."),
     Fails(["encode", "--play"], "No input provided."),
     ?_assertEqual(#{exit => 1, out => "Run with --help for usage information.\n",
                     err => "ERROR: No command specified.\n", play => none}, Run([]))]
    ++ [?_assert(begin
                     #{exit := 0, out := Out} = Run(Args),
                     string:find(Out, "USAGE:\n  morse <command> [options] <input>\n") =/= nomatch
                 end) || Args <- [["--help"], ["-h"], ["encode", "--help", "x"]]].
