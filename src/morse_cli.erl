%% The command line: what to print, where, and what to play, for a list of
%% arguments. morse:main/1 does the printing and the playing.
-module(morse_cli).

-export([run/1]).

-define(WIDTH, 56).

help() ->
    lists:append([Line ++ "\n" || Line <-
        ["╔══════════════════════════════════════════════════╗",
         "║           Morse Code Converter v1.0.0            ║",
         "╚══════════════════════════════════════════════════╝",
         "",
         "USAGE:",
         "  morse <command> [options] <input>",
         "",
         "COMMANDS:",
         "  encode    Convert plain text to Morse code",
         "  decode    Convert Morse code to plain text",
         "",
         "OPTIONS:",
         "  --play    Play audio tones while printing output",
         "  --help    Show this help message",
         "",
         "MORSE FORMAT:",
         "  . = dot      - = dash",
         "  (space)  = letter separator",
         "  /        = word separator",
         "",
         "EXAMPLES:",
         "  morse encode \"Hello World\"",
         "  morse encode --play \"SOS\"",
         "  morse decode \"... --- ...\"",
         "  morse decode --play \".... . .-.. .-.. --- / .-- --- .-. .-.. -..\"",
         "",
         "SUPPORTED CHARACTERS:",
         "  A-Z, 0-9, and punctuation: . , ? ! - / @ ( )"]]).

failure(Message) -> #{exit => 1, out => "", err => "ERROR: " ++ Message ++ "\n", play => none}.

success(Text) -> #{exit => 0, out => Text, err => "", play => none}.

%% A heading line, filled with rules to the Java version's width.
rule(Heading) -> Heading ++ lists:duplicate(?WIDTH - length(Heading), $─) ++ "\n".

%% What to do for these arguments, the program's name left out: a map with
%% the exit code, what to print on standard output and standard error, and
%% the Morse code to play once standard output is printed, after which main
%% prints "♪ Done.".
-spec run([string()]) -> #{exit := 0 | 1, out := string(), err := string(), play := string() | none}.
run([]) ->
    (failure("No command specified."))#{out => "Run with --help for usage information.\n"};
run([First | _]) when First =:= "--help"; First =:= "-h" ->
    success(help());
run([First | Rest]) ->
    Command = string:lowercase(First),
    case Command of
        "gui" -> failure("morse-erlang has no GUI. Use 'encode' or 'decode'.");
        _ when Command =/= "encode", Command =/= "decode" ->
            failure("Unknown command: '" ++ First ++ "'. Expected 'encode' or 'decode'.");
        _ ->
            case lists:member("--help", Rest) of
                true -> success(help());
                false -> convert(Command =:= "encode", Rest)
            end
    end.

convert(Encoding, Rest) ->
    Input = morse_converter:trim(lists:append(lists:join(" ", [A || A <- Rest, A =/= "--play"]))),
    Result = case Input of
                 "" -> {error, "No input provided."};
                 _ when Encoding -> morse_converter:encode(Input);
                 _ -> morse_converter:decode(Input)
             end,
    case Result of
        {error, Message} -> failure(Message);
        {ok, Output} ->
            {InLabel, OutLabel} = case Encoding of true -> {"Text", "Morse"}; false -> {"Morse", "Text"} end,
            Frame = rule("┌─ Input (" ++ InLabel ++ ") ") ++ "│  " ++ Input ++ "\n"
                ++ rule("├─ Output (" ++ OutLabel ++ ") ") ++ "│  " ++ Output ++ "\n"
                ++ "└" ++ lists:duplicate(?WIDTH, $─) ++ "\n",
            case lists:member("--play", Rest) of
                true ->
                    #{exit => 0, out => Frame ++ "\n♪ Playing Morse tones...\n", err => "",
                      play => case Encoding of true -> Output; false -> Input end};
                false -> success(Frame)
            end
    end.
