%% Converts text to Morse code and back. Letters are separated by one space,
%% words by " / ". A port of org.tauasa.apps.morse.MorseConverter.
%%
%% Strings are lists of Unicode code points, as unicode:characters_to_list/1
%% gives them.
-module(morse_converter).

-export([encode/1, decode/1, encode_map/0, trim/1]).

-define(WHITESPACE, " \t\n\r\f\v").

table() ->
    [%% Letters
     {"A", ".-"},    {"B", "-..."},  {"C", "-.-."},  {"D", "-.."},
     {"E", "."},     {"F", "..-."},  {"G", "--."},   {"H", "...."},
     {"I", ".."},    {"J", ".---"},  {"K", "-.-"},   {"L", ".-.."},
     {"M", "--"},    {"N", "-."},    {"O", "---"},   {"P", ".--."},
     {"Q", "--.-"},  {"R", ".-."},   {"S", "..."},   {"T", "-"},
     {"U", "..-"},   {"V", "...-"},  {"W", ".--"},   {"X", "-..-"},
     {"Y", "-.--"},  {"Z", "--.."},
     %% Digits
     {"0", "-----"}, {"1", ".----"}, {"2", "..---"}, {"3", "...--"},
     {"4", "....-"}, {"5", "....."}, {"6", "-...."}, {"7", "--..."},
     {"8", "---.."}, {"9", "----."},
     %% Punctuation
     {".", ".-.-.-"}, {",", "--..--"}, {"?", "..--.."},
     {"!", "-.-.--"}, {"-", "-....-"}, {"/", "-..-."},
     {"@", ".--.-."}, {"(", "-.--."},  {")", "-.--.-"}].

%% The table, character to code.
-spec encode_map() -> #{string() => string()}.
encode_map() -> maps:from_list(table()).

%% The string without whitespace at either end.
-spec trim(string()) -> string().
trim(String) -> string:trim(String, both, ?WHITESPACE).

blank(String) -> trim(String) =:= "".

%% Encodes plain text. Case doesn't matter, and any run of whitespace is one
%% word break.
-spec encode(string()) -> {ok, string()} | {error, string()}.
encode(Text) ->
    case blank(Text) of
        true -> {error, "Input text must not be empty."};
        false ->
            Words = string:lexemes(string:uppercase(trim(Text)), ?WHITESPACE),
            join_all(" / ", [encode_word(Word) || Word <- Words])
    end.

encode_word(Word) ->
    Map = encode_map(),
    %% One character as a person sees it, so a letter and its accent stay together.
    Characters = [unicode:characters_to_list([G]) || G <- string:to_graphemes(Word)],
    Codes = lists:map(
              fun({Position, Character}) ->
                      case maps:find(Character, Map) of
                          {ok, Code} -> {ok, Code};
                          error ->
                              {error, lists:flatten(
                                        io_lib:format("Unsupported character: '~ts' (position ~B in word \"~ts\").",
                                                      [Character, Position, Word]))}
                      end
              end,
              lists:zip(lists:seq(1, length(Characters)), Characters)),
    join_all(" ", Codes).

%% Decodes Morse code: '.' and '-', one space between letters, " / " between
%% words.
-spec decode(string()) -> {ok, string()} | {error, string()}.
decode(Morse) ->
    case blank(Morse) of
        true -> {error, "Input Morse code must not be empty."};
        false ->
            Normalised = re:replace(trim(Morse), " {2,}", " ", [global, unicode, {return, list}]),
            join_all(" ", [decode_word(Word) || Word <- string:split(Normalised, " / ", all)])
    end.

decode_word(Word) ->
    Lookup = maps:from_list([{Code, Character} || {Character, Code} <- table()]),
    Codes = [Code || Code <- string:split(trim(Word), " ", all), Code =/= ""],
    join_all("", [case maps:find(Code, Lookup) of
                      {ok, Character} -> {ok, Character};
                      error -> {error, "Unknown Morse sequence: '" ++ Code ++ "'."}
                  end || Code <- Codes]).

%% The parts joined with a separator, or the first error among them.
join_all(Separator, Results) ->
    case [Message || {error, Message} <- Results] of
        [Message | _] -> {error, Message};
        [] -> {ok, lists:append(lists:join(Separator, [Part || {ok, Part} <- Results]))}
    end.
