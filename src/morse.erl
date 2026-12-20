%% morse: converts text to Morse code and back, and can play it as tones.
%% A command-line port of https://github.com/Samoan-Radio-Shack/morse.
%%
%% The escript's entry point: runs the command line, prints what it says,
%% plays the tones, and exits.
-module(morse).

-export([main/1]).

-spec main([string()]) -> no_return().
main(Args) ->
    io:setopts(standard_io, [{encoding, unicode}]),
    io:setopts(standard_error, [{encoding, unicode}]),
    %% An escript's arguments are lists of Unicode code points already.
    #{exit := Code, out := Out, err := Err, play := Play} = morse_cli:run(Args),
    io:put_chars(standard_error, Err),
    io:put_chars(Out),
    case Play of
        none -> ok;
        Morse ->
            morse_player:play(Morse, fun(Warning) -> io:put_chars(standard_error, Warning ++ "\n") end),
            io:put_chars("♪ Done.\n")
    end,
    halt(Code).
