port module Main exposing (main)

{-| Tiny Tuner — an engraved urtext page that listens.

The cents meter is a five-line staff: the detected pitch rides it as a
notehead, sharp floating above the center line, flat sinking below.

-}

import Browser
import Browser.Events
import Html exposing (Html, button, div, input, main_, option, select, span, text)
import Html.Attributes as A
import Html.Events exposing (onClick, onInput)
import Json.Decode as D
import Json.Encode as E
import Svg exposing (Svg)
import Svg.Attributes as SA



-- PORTS


port pitchFrame : (D.Value -> msg) -> Sub msg


port engineError : (String -> msg) -> Sub msg


port devicesIn : (D.Value -> msg) -> Sub msg


port selectDevice : String -> Cmd msg


port persist : ( String, String ) -> Cmd msg


port setTheme : String -> Cmd msg



-- MAIN


main : Program D.Value Model Msg
main =
    Browser.element
        { init = init
        , update = update
        , view = view
        , subscriptions = subscriptions
        }



-- MODEL


type ViewMode
    = Meter
    | Neck


type Theme
    = Light
    | Dark


type alias PitchData =
    { freq : Maybe Float
    , clarity : Float
    , level : Float
    }


type alias Shown =
    { midi : Int
    , cents : Float
    , freq : Float
    , inTune : Bool
    }


type alias Preset =
    { hz : Float
    , era : String
    , note : String
    }


type alias Tuning =
    { name : String
    , midis : List Int -- six open strings, low to high
    }


type alias TuningDraft =
    { name : String
    , notes : String
    , problem : Maybe String
    }


type alias Model =
    { mode : ViewMode
    , theme : Theme
    , refIndex : Int
    , shown : Maybe Shown
    , level : Float
    , silent : Int
    , error : Maybe String
    , devices : List String
    , device : Maybe String
    , userTunings : List Tuning
    , tuningName : String
    , draft : Maybe TuningDraft
    }


standardMidis : List Int
standardMidis =
    [ 40, 45, 50, 55, 59, 64 ]


builtinTunings : List Tuning
builtinTunings =
    [ Tuning "Standard" standardMidis
    , Tuning "Drop D" [ 38, 45, 50, 55, 59, 64 ]
    , Tuning "DADGAD" [ 38, 45, 50, 55, 57, 62 ]
    , Tuning "Open G" [ 38, 43, 50, 55, 59, 62 ]
    , Tuning "Open D" [ 38, 45, 50, 54, 57, 62 ]
    , Tuning "Lute (Renaissance)" [ 40, 45, 50, 54, 59, 64 ]
    ]


allTunings : Model -> List Tuning
allTunings model =
    builtinTunings ++ model.userTunings


currentTuning : Model -> Tuning
currentTuning model =
    allTunings model
        |> List.filter (\t -> t.name == model.tuningName)
        |> List.head
        |> Maybe.withDefault (Tuning "Standard" standardMidis)


isUserTuning : Model -> String -> Bool
isUserTuning model name =
    List.any (\t -> t.name == name) model.userTunings


tuningDecoder : D.Decoder Tuning
tuningDecoder =
    D.map2 Tuning
        (D.field "name" D.string)
        (D.field "midis" (D.list D.int))


encodeTunings : List Tuning -> String
encodeTunings tunings =
    E.encode 0
        (E.list
            (\t ->
                E.object
                    [ ( "name", E.string t.name )
                    , ( "midis", E.list E.int t.midis )
                    ]
            )
            tunings
        )


presets : List Preset
presets =
    [ Preset 392 "French Baroque" "a whole tone below A440"
    , Preset 415 "Baroque" "a semitone below A440"
    , Preset 430 "Classical" "common in the Classical era"
    , Preset 432 "Verdi" "endorsed by Verdi in 1884"
    , Preset 440 "Standard" "ISO 16, the modern default"
    , Preset 442 "Orchestral" "used by many European orchestras"
    , Preset 466 "Chorton" "a semitone above A440"
    ]


standardIndex : Int
standardIndex =
    4


presetAt : Int -> Preset
presetAt i =
    List.drop i presets
        |> List.head
        |> Maybe.withDefault (Preset 440 "Standard" "ISO 16, the modern default")


currentRef : Model -> Float
currentRef model =
    .hz (presetAt model.refIndex)


init : D.Value -> ( Model, Cmd Msg )
init flags =
    let
        savedRef =
            D.decodeValue (D.field "refHz" (D.nullable D.float)) flags
                |> Result.withDefault Nothing

        savedTheme =
            D.decodeValue (D.field "theme" D.string) flags
                |> Result.withDefault "light"

        startMode =
            D.decodeValue (D.field "mode" D.string) flags
                |> Result.withDefault "meter"

        refIndex =
            savedRef
                |> Maybe.andThen indexOfHz
                |> Maybe.withDefault standardIndex

        savedTunings =
            D.decodeValue (D.field "tunings" (D.list tuningDecoder)) flags
                |> Result.withDefault []

        savedTuningName =
            D.decodeValue (D.field "tuning" D.string) flags
                |> Result.withDefault "Standard"

        knownNames =
            List.map .name (builtinTunings ++ savedTunings)
    in
    ( { mode =
            if startMode == "neck" then
                Neck

            else
                Meter
      , theme =
            if savedTheme == "dark" then
                Dark

            else
                Light
      , refIndex = refIndex
      , shown = Nothing
      , level = 0
      , silent = 0
      , error = Nothing
      , devices = []
      , device = Nothing
      , userTunings = savedTunings
      , tuningName =
            if List.member savedTuningName knownNames then
                savedTuningName

            else
                "Standard"
      , draft = Nothing
      }
    , Cmd.none
    )


indexOfHz : Float -> Maybe Int
indexOfHz hz =
    presets
        |> List.indexedMap Tuple.pair
        |> List.filter (\( _, p ) -> p.hz == hz)
        |> List.head
        |> Maybe.map Tuple.first



-- UPDATE


type Msg
    = GotFrame D.Value
    | GotError String
    | GotDevices D.Value
    | SelectDevice String
    | SetMode ViewMode
    | SetRef Int
    | CycleRef Int
    | SetTuning String
    | CycleTuning
    | StartDraft
    | DraftName String
    | DraftNotes String
    | SaveDraft
    | CancelDraft
    | DeleteTuning
    | ToggleTheme
    | KeyDown String
    | NoOp


update : Msg -> Model -> ( Model, Cmd Msg )
update msg model =
    case msg of
        GotFrame value ->
            case D.decodeValue frameDecoder value of
                Ok frame ->
                    ( applyFrame frame model, Cmd.none )

                Err _ ->
                    ( model, Cmd.none )

        GotError message ->
            ( { model | error = Just message }, Cmd.none )

        GotDevices value ->
            case D.decodeValue devicesDecoder value of
                Ok ( all, current ) ->
                    ( { model | devices = all, device = Just current, error = Nothing }
                    , Cmd.none
                    )

                Err _ ->
                    ( model, Cmd.none )

        SelectDevice name ->
            ( { model | device = Just name }
            , Cmd.batch [ selectDevice name, persist ( "device", name ) ]
            )

        SetMode mode ->
            ( { model | mode = mode }, Cmd.none )

        SetRef i ->
            setRef i model

        CycleRef delta ->
            setRef (modBy (List.length presets) (model.refIndex + delta)) model

        SetTuning name ->
            if List.any (\t -> t.name == name) (allTunings model) then
                ( { model | tuningName = name }, persist ( "tuning", name ) )

            else
                ( model, Cmd.none )

        CycleTuning ->
            let
                names =
                    List.map .name (allTunings model)

                next =
                    (names ++ names)
                        |> List.drop 1
                        |> List.map2 Tuple.pair names
                        |> List.filter (\( cur, _ ) -> cur == model.tuningName)
                        |> List.head
                        |> Maybe.map Tuple.second
                        |> Maybe.withDefault "Standard"
            in
            update (SetTuning next) model

        StartDraft ->
            ( { model | draft = Just (TuningDraft "" "" Nothing) }, Cmd.none )

        DraftName name ->
            ( { model | draft = Maybe.map (\d -> { d | name = name }) model.draft }
            , Cmd.none
            )

        DraftNotes notes ->
            ( { model | draft = Maybe.map (\d -> { d | notes = notes }) model.draft }
            , Cmd.none
            )

        CancelDraft ->
            ( { model | draft = Nothing }, Cmd.none )

        SaveDraft ->
            saveDraft model

        DeleteTuning ->
            if isUserTuning model model.tuningName then
                let
                    remaining =
                        List.filter (\t -> t.name /= model.tuningName) model.userTunings
                in
                ( { model | userTunings = remaining, tuningName = "Standard" }
                , Cmd.batch
                    [ persist ( "tunings", encodeTunings remaining )
                    , persist ( "tuning", "Standard" )
                    ]
                )

            else
                ( model, Cmd.none )

        ToggleTheme ->
            let
                next =
                    if model.theme == Light then
                        Dark

                    else
                        Light

                name =
                    if next == Dark then
                        "dark"

                    else
                        "light"
            in
            ( { model | theme = next }
            , Cmd.batch [ setTheme name, persist ( "theme", name ) ]
            )

        KeyDown key ->
            handleKey key model

        NoOp ->
            ( model, Cmd.none )


setRef : Int -> Model -> ( Model, Cmd Msg )
setRef i model =
    if i >= 0 && i < List.length presets then
        ( { model | refIndex = i, shown = Nothing }
        , persist ( "refHz", String.fromFloat (.hz (presetAt i)) )
        )

    else
        ( model, Cmd.none )


saveDraft : Model -> ( Model, Cmd Msg )
saveDraft model =
    case model.draft of
        Nothing ->
            ( model, Cmd.none )

        Just draft ->
            let
                fail problem =
                    ( { model | draft = Just { draft | problem = Just problem } }
                    , Cmd.none
                    )
            in
            case parseNotes draft.notes of
                Err problem ->
                    fail problem

                Ok midis ->
                    let
                        name =
                            String.trim draft.name
                    in
                    if String.isEmpty name then
                        fail "give it a name"

                    else if List.any (\t -> t.name == name) (allTunings model) then
                        fail ("a tuning named " ++ name ++ " already exists")

                    else
                        let
                            updated =
                                model.userTunings ++ [ Tuning name midis ]
                        in
                        ( { model
                            | userTunings = updated
                            , tuningName = name
                            , draft = Nothing
                          }
                        , Cmd.batch
                            [ persist ( "tunings", encodeTunings updated )
                            , persist ( "tuning", name )
                            ]
                        )


handleKey : String -> Model -> ( Model, Cmd Msg )
handleKey key model =
    if model.draft /= Nothing then
        -- a text field owns the keyboard; only Enter and Escape act
        case key of
            "Enter" ->
                update SaveDraft model

            "Escape" ->
                update CancelDraft model

            _ ->
                ( model, Cmd.none )

    else
    case key of
        "t" ->
            update CycleTuning model

        "f" ->
            update
                (SetMode
                    (if model.mode == Meter then
                        Neck

                     else
                        Meter
                    )
                )
                model

        "d" ->
            update ToggleTheme model

        "ArrowLeft" ->
            update (CycleRef -1) model

        "ArrowRight" ->
            update (CycleRef 1) model

        _ ->
            case String.toInt key of
                Just n ->
                    if n >= 1 && n <= List.length presets then
                        update (SetRef (n - 1)) model

                    else
                        ( model, Cmd.none )

                Nothing ->
                    ( model, Cmd.none )


-- TUNING NOTE PARSER


type alias RawNote =
    { pc : Int -- pitch class 0..11
    , octave : Maybe Int
    }


pitchClassOf : Char -> Maybe Int
pitchClassOf c =
    case Char.toUpper c of
        'C' ->
            Just 0

        'D' ->
            Just 2

        'E' ->
            Just 4

        'F' ->
            Just 5

        'G' ->
            Just 7

        'A' ->
            Just 9

        'B' ->
            Just 11

        _ ->
            Nothing


{-| Accepts "D A D G A D", "C A D F# B E", "Bb2 F2 ...", or a compact
run like "DADGAD" (compact form reads every letter as a note, so flats
need the spaced form). Octaves are optional; without one, each string
takes the octave closest to its standard-tuning neighbor.
-}
parseNotes : String -> Result String (List Int)
parseNotes input =
    let
        trimmed =
            String.trim input

        spaced =
            String.contains " " trimmed || String.contains "," trimmed

        raws =
            if spaced then
                trimmed
                    |> String.replace "," " "
                    |> String.words
                    |> List.map parseToken
                    |> allJust

            else
                parseCompact (String.toList trimmed)
    in
    case raws of
        Nothing ->
            Err "couldn’t read that — try six notes like D A D G A D"

        Just notes ->
            if List.length notes /= 6 then
                Err "need six notes, low string first"

            else
                Ok (List.map2 resolveOctave standardMidis notes)


parseToken : String -> Maybe RawNote
parseToken token =
    case String.toList token of
        first :: rest ->
            pitchClassOf first
                |> Maybe.andThen
                    (\pc ->
                        case rest of
                            [] ->
                                Just (RawNote pc Nothing)

                            accidental :: more ->
                                if accidental == '#' || accidental == '♯' then
                                    finishToken (pc + 1) more

                                else if accidental == 'b' || accidental == '♭' then
                                    finishToken (pc - 1) more

                                else
                                    finishToken pc rest
                    )

        [] ->
            Nothing


finishToken : Int -> List Char -> Maybe RawNote
finishToken pc chars =
    case chars of
        [] ->
            Just (RawNote (modBy 12 pc) Nothing)

        [ digit ] ->
            String.toInt (String.fromChar digit)
                |> Maybe.map (\o -> RawNote (modBy 12 pc) (Just o))

        _ ->
            Nothing


parseCompact : List Char -> Maybe (List RawNote)
parseCompact chars =
    let
        step c acc =
            acc
                |> Maybe.andThen
                    (\notes ->
                        if c == '#' || c == '♯' then
                            mapLast (\n -> { n | pc = modBy 12 (n.pc + 1) }) notes

                        else if c == '♭' then
                            mapLast (\n -> { n | pc = modBy 12 (n.pc - 1) }) notes

                        else
                            case pitchClassOf c of
                                Just pc ->
                                    Just (notes ++ [ RawNote pc Nothing ])

                                Nothing ->
                                    Nothing
                    )
    in
    List.foldl step (Just []) chars


mapLast : (a -> a) -> List a -> Maybe (List a)
mapLast f xs =
    case List.reverse xs of
        last :: front ->
            Just (List.reverse (f last :: front))

        [] ->
            Nothing


allJust : List (Maybe a) -> Maybe (List a)
allJust =
    List.foldr (Maybe.map2 (::)) (Just [])


{-| Explicit octave wins; otherwise pick the midi of this pitch class
nearest the standard tuning's open string (ties go low).
-}
resolveOctave : Int -> RawNote -> Int
resolveOctave anchor raw =
    case raw.octave of
        Just o ->
            (o + 1) * 12 + raw.pc

        Nothing ->
            List.range 0 9
                |> List.map (\k -> raw.pc + 12 * k)
                |> List.sortBy (\m -> ( abs (m - anchor), m ))
                |> List.head
                |> Maybe.withDefault anchor


devicesDecoder : D.Decoder ( List String, String )
devicesDecoder =
    D.map2 Tuple.pair
        (D.field "all" (D.list D.string))
        (D.field "current" D.string)


frameDecoder : D.Decoder PitchData
frameDecoder =
    D.map3 PitchData
        (D.field "freq" (D.nullable D.float))
        (D.field "clarity" D.float)
        (D.field "level" D.float)


{-| Frames arrive ~15/s. A note is held on screen through brief dropouts
(10 silent frames ≈ 0.7s); cents are smoothed while the note is stable;
the in-tune signal, once earned, holds for the life of the note.
-}
applyFrame : PitchData -> Model -> Model
applyFrame frame model =
    case frame.freq of
        Nothing ->
            let
                silent =
                    model.silent + 1
            in
            { model
                | level = frame.level
                , silent = silent
                , shown =
                    if silent > 10 then
                        Nothing

                    else
                        model.shown
            }

        Just freq ->
            let
                exact =
                    midiFloat (currentRef model) freq

                nearest =
                    round exact

                rawCents =
                    (exact - toFloat nearest) * 100

                cents =
                    case model.shown of
                        Just sh ->
                            if sh.midi == nearest then
                                sh.cents + 0.4 * (rawCents - sh.cents)

                            else
                                rawCents

                        Nothing ->
                            rawCents

                tunedNow =
                    abs cents <= 3

                held =
                    case model.shown of
                        Just sh ->
                            tunedNow || (sh.midi == nearest && sh.inTune)

                        Nothing ->
                            tunedNow
            in
            { model
                | level = frame.level
                , silent = 0
                , shown = Just (Shown nearest cents freq held)
            }


midiFloat : Float -> Float -> Float
midiFloat ref freq =
    69 + 12 * logBase 2 (freq / ref)



-- SUBSCRIPTIONS


subscriptions : Model -> Sub Msg
subscriptions _ =
    Sub.batch
        [ pitchFrame GotFrame
        , engineError GotError
        , devicesIn GotDevices
        , Browser.Events.onKeyDown (D.map KeyDown (D.field "key" D.string))
        ]



-- NOTE NAMES


type Accidental
    = Natural
    | Sharp


noteParts : Int -> ( String, Accidental )
noteParts midi =
    case modBy 12 midi of
        0 ->
            ( "C", Natural )

        1 ->
            ( "C", Sharp )

        2 ->
            ( "D", Natural )

        3 ->
            ( "D", Sharp )

        4 ->
            ( "E", Natural )

        5 ->
            ( "F", Natural )

        6 ->
            ( "F", Sharp )

        7 ->
            ( "G", Natural )

        8 ->
            ( "G", Sharp )

        9 ->
            ( "A", Natural )

        10 ->
            ( "A", Sharp )

        _ ->
            ( "B", Natural )


octaveOf : Int -> Int
octaveOf midi =
    midi // 12 - 1



-- VIEW


view : Model -> Html Msg
view model =
    main_ [ A.class "page" ]
        [ viewTitlebar model
        , viewRunningHead model
        , case model.mode of
            Meter ->
                viewMeterPage model

            Neck ->
                viewNeckPage model
        , viewColophon model
        ]


viewTitlebar : Model -> Html Msg
viewTitlebar model =
    div [ A.class "titlebar", A.attribute "data-tauri-drag-region" "" ]
        [ button
            [ A.class "theme-toggle"
            , onClick ToggleTheme
            , A.attribute "aria-label" "Switch between light and dark (D)"
            , A.title "Light / dark · D"
            ]
            [ themeMark model.theme ]
        ]


themeMark : Theme -> Svg msg
themeMark theme =
    Svg.svg [ SA.viewBox "0 0 16 16", SA.width "14", SA.height "14", SA.class "theme-mark" ]
        [ Svg.circle [ SA.cx "8", SA.cy "8", SA.r "6", SA.fill "none", SA.strokeWidth "1" ] []
        , Svg.path
            [ SA.d
                (if theme == Light then
                    "M8 2 A6 6 0 0 1 8 14 Z"

                 else
                    "M8 2 A6 6 0 0 0 8 14 Z"
                )
            ]
            []
        ]


viewRunningHead : Model -> Html Msg
viewRunningHead model =
    div [ A.class "running-head" ]
        [ headWord model Meter "Tuner" "F"
        , span [ A.class "head-rule", A.attribute "aria-hidden" "true" ] []
        , headWord model Neck "Fretboard" "F"
        ]


headWord : Model -> ViewMode -> String -> String -> Html Msg
headWord model mode label key =
    button
        [ A.classList [ ( "head-word", True ), ( "active", model.mode == mode ) ]
        , onClick (SetMode mode)
        , A.attribute "aria-pressed"
            (if model.mode == mode then
                "true"

             else
                "false"
            )
        , A.title (label ++ " · " ++ key)
        ]
        [ text label ]



-- TUNER PAGE


viewMeterPage : Model -> Html Msg
viewMeterPage model =
    div [ A.class "body" ]
        [ viewNoteBlock model
        , case model.error of
            Just message ->
                viewEngineError message

            Nothing ->
                viewStaff model
        ]


viewNoteBlock : Model -> Html Msg
viewNoteBlock model =
    case model.shown of
        Just shown ->
            let
                ( letter, accidental ) =
                    noteParts shown.midi
            in
            div [ A.class "note-block" ]
                [ div
                    [ A.classList
                        [ ( "note-row", True )
                        , ( "in-tune", shown.inTune )
                        ]
                    ]
                    [ span [ A.class "note-letter" ] [ text letter ]
                    , if accidental == Sharp then
                        sharpMark

                      else
                        text ""
                    , span [ A.class "note-octave" ]
                        [ text (String.fromInt (octaveOf shown.midi)) ]
                    ]
                , div [ A.class "metrics" ]
                    [ span
                        [ A.classList
                            [ ( "cents-value", True )
                            , ( "in-tune", shown.inTune )
                            ]
                        ]
                        [ text (centsLabel shown) ]
                    , span [ A.class "metric-sep" ] [ text " · " ]
                    , span [ A.class "freq-value" ]
                        [ text (formatHz shown.freq ++ " Hz") ]
                    ]
                ]

        Nothing ->
            div [ A.class "note-block idle" ]
                [ div [ A.class "note-row" ] [ wholeRest ]
                , div [ A.class "metrics" ]
                    [ span [ A.class "listening" ] [ text "listening" ] ]
                ]


centsLabel : Shown -> String
centsLabel shown =
    let
        c =
            round shown.cents
    in
    if shown.inTune then
        "in tune"

    else if c > 0 then
        "+" ++ String.fromInt c ++ "¢"

    else
        String.fromInt c ++ "¢"


formatHz : Float -> String
formatHz freq =
    let
        tenths =
            round (freq * 10)
    in
    String.fromInt (tenths // 10) ++ "." ++ String.fromInt (modBy 10 tenths)


sharpPaths : List (Svg msg)
sharpPaths =
    [ Svg.path [ SA.d "M8 6 V54", SA.strokeWidth "1.8", SA.fill "none" ] []
    , Svg.path [ SA.d "M16 4 V52", SA.strokeWidth "1.8", SA.fill "none" ] []
    , Svg.path [ SA.d "M3 27 L21 20 L21 26 L3 33 Z", SA.stroke "none" ] []
    , Svg.path [ SA.d "M3 43 L21 36 L21 42 L3 49 Z", SA.stroke "none" ] []
    ]


sharpMark : Html msg
sharpMark =
    Svg.svg
        [ SA.viewBox "0 0 24 60"
        , SA.class "accidental"
        , SA.width "26"
        , SA.height "64"
        ]
        sharpPaths


sharpMarkSmall : Html msg
sharpMarkSmall =
    Svg.svg
        [ SA.viewBox "0 0 24 60"
        , SA.class "accidental-sm"
        , SA.width "11"
        , SA.height "27"
        ]
        sharpPaths


wholeRest : Svg msg
wholeRest =
    Svg.svg
        [ SA.viewBox "0 0 48 24"
        , SA.class "whole-rest"
        , SA.width "48"
        , SA.height "24"
        ]
        [ Svg.path [ SA.d "M4 6 H44", SA.strokeWidth "1" ] []
        , Svg.rect [ SA.x "15", SA.y "6", SA.width "18", SA.height "8", SA.stroke "none" ] []
        ]


viewEngineError : String -> Html msg
viewEngineError message =
    div [ A.class "engine-error" ]
        [ div [ A.class "error-title" ] [ text message ]
        , div [ A.class "error-hint" ]
            [ text "Allow the microphone in System Settings → Privacy & Security → Microphone, then reopen Tiny Tuner." ]
        ]


{-| The staff. Five hairlines 25 cents apart; the notehead rides from
−50¢ (bottom line) to +50¢ (top line), in tune on the center line.
-}
viewStaff : Model -> Html Msg
viewStaff model =
    let
        centerY =
            60.0

        offsetY =
            case model.shown of
                Just shown ->
                    clamp (-55) 55 shown.cents * -0.72

                Nothing ->
                    0
    in
    div [ A.class "staff-wrap" ]
        [ Svg.svg
            [ SA.viewBox "0 0 320 130"
            , SA.class "staff"
            , SA.preserveAspectRatio "xMidYMid meet"
            ]
            (staffLines
                ++ [ staffLabel 300 20 "end" "staff-word" "sharp" (isSharpSide model)
                   , staffLabel 300 108 "end" "staff-word" "flat" (isFlatSide model)
                   , dynamicsMark model
                   ]
                ++ (case model.shown of
                        Just shown ->
                            [ Svg.g
                                [ SA.class
                                    (if shown.inTune then
                                        "notehead in-tune"

                                     else
                                        "notehead"
                                    )
                                , A.attribute "style"
                                    ("transform: translateY("
                                        ++ String.fromFloat offsetY
                                        ++ "px)"
                                    )
                                ]
                                [ Svg.ellipse
                                    [ SA.cx "160"
                                    , SA.cy (String.fromFloat centerY)
                                    , SA.rx "9.5"
                                    , SA.ry "6.5"
                                    , SA.transform "rotate(-14 160 60)"
                                    , SA.stroke "none"
                                    ]
                                    []
                                ]
                            ]

                        Nothing ->
                            []
                   )
            )
        ]


staffLines : List (Svg msg)
staffLines =
    [ 24, 42, 60, 78, 96 ]
        |> List.map
            (\y ->
                Svg.line
                    [ SA.x1 "10"
                    , SA.x2 "310"
                    , SA.y1 (String.fromFloat y)
                    , SA.y2 (String.fromFloat y)
                    , SA.class
                        (if y == 60 then
                            "staff-line center"

                         else
                            "staff-line"
                        )
                    ]
                    []
            )


isSharpSide : Model -> Bool
isSharpSide model =
    case model.shown of
        Just shown ->
            not shown.inTune && shown.cents > 8

        Nothing ->
            False


isFlatSide : Model -> Bool
isFlatSide model =
    case model.shown of
        Just shown ->
            not shown.inTune && shown.cents < -8

        Nothing ->
            False


staffLabel : Float -> Float -> String -> String -> String -> Bool -> Svg msg
staffLabel x y anchor klass word lit =
    Svg.text_
        [ SA.x (String.fromFloat x)
        , SA.y (String.fromFloat y)
        , SA.textAnchor anchor
        , SA.class
            (if lit then
                klass ++ " lit"

             else
                klass
            )
        ]
        [ Svg.text word ]


{-| Mic level as an engraved dynamic marking at the staff's left foot. -}
dynamicsMark : Model -> Svg msg
dynamicsMark model =
    let
        word =
            if model.level < 0.004 then
                ""

            else if model.level < 0.02 then
                "p"

            else if model.level < 0.06 then
                "mp"

            else if model.level < 0.14 then
                "mf"

            else
                "f"
    in
    Svg.text_
        [ SA.x "10"
        , SA.y "124"
        , SA.class "staff-word dynamics"
        ]
        [ Svg.text word ]



-- FRETBOARD PAGE


{-| Strings in display order: treble at the top, bass at the bottom
(standard chart order).
-}
displayStrings : Tuning -> List Int
displayStrings tuning =
    List.reverse tuning.midis


{-| A string's open-note label at the nut: letter, plus a small
engraved sharp when the note needs one.
-}
stringLabel : Float -> Int -> Svg msg
stringLabel y midi =
    let
        ( letter, acc ) =
            noteParts midi
    in
    Svg.g []
        (Svg.text_
            [ SA.x "8"
            , SA.y (String.fromFloat (y + 3.5))
            , SA.textAnchor "middle"
            , SA.class "string-label"
            ]
            [ Svg.text letter ]
            :: (if acc == Sharp then
                    [ Svg.g
                        [ SA.class "mini-sharp"
                        , SA.transform ("translate(14 " ++ String.fromFloat (y - 6.5) ++ ")")
                        ]
                        [ Svg.path [ SA.d "M2.8 0.8 V13", SA.strokeWidth "0.9", SA.fill "none" ] []
                        , Svg.path [ SA.d "M6 0 V12.2", SA.strokeWidth "0.9", SA.fill "none" ] []
                        , Svg.path [ SA.d "M0.6 5.6 L8.2 3.3 L8.2 5.3 L0.6 7.6 Z", SA.stroke "none" ] []
                        , Svg.path [ SA.d "M0.6 9.8 L8.2 7.5 L8.2 9.5 L0.6 11.8 Z", SA.stroke "none" ] []
                        ]
                    ]

                else
                    []
               )
        )


viewNeckPage : Model -> Html Msg
viewNeckPage model =
    div [ A.class "body" ]
        [ viewNeckCaption model
        , viewNeck model
        , viewTuningRow model
        ]


viewTuningRow : Model -> Html Msg
viewTuningRow model =
    case model.draft of
        Just draft ->
            div []
                [ div [ A.class "tuning-editor" ]
                    [ input
                        [ A.class "tuning-input name"
                        , A.placeholder "Name"
                        , A.value draft.name
                        , onInput DraftName
                        ]
                        []
                    , input
                        [ A.class "tuning-input notes"
                        , A.placeholder "C A D F# B E"
                        , A.value draft.notes
                        , onInput DraftNotes
                        , A.title "Six notes, low string first; octave digits optional"
                        ]
                        []
                    , button [ A.class "tuning-action", onClick SaveDraft ] [ text "Save" ]
                    , button [ A.class "tuning-action", onClick CancelDraft ] [ text "Cancel" ]
                    ]
                , div [ A.class "tuning-problem" ]
                    [ text (Maybe.withDefault "" draft.problem) ]
                ]

        Nothing ->
            div [ A.class "tuning-row" ]
                [ span [ A.class "tuning-label" ] [ text "Tuning" ]
                , span [ A.class "tuning-select-wrap" ]
                    [ select
                        [ A.class "tuning-select"
                        , A.title "Change tuning · T cycles"
                        , A.value model.tuningName
                        , onInput
                            (\v ->
                                if v == "__add__" then
                                    StartDraft

                                else
                                    SetTuning v
                            )
                        ]
                        ((allTunings model
                            |> List.map
                                (\t ->
                                    option
                                        [ A.value t.name
                                        , A.selected (t.name == model.tuningName)
                                        ]
                                        [ text t.name ]
                                )
                         )
                            ++ [ option [ A.value "__add__" ] [ text "Add new…" ] ]
                        )
                    , selectCaret
                    ]
                , if isUserTuning model model.tuningName then
                    button
                        [ A.class "tuning-action"
                        , onClick DeleteTuning
                        , A.title ("Delete " ++ model.tuningName)
                        ]
                        [ text "Delete" ]

                  else
                    text ""
                ]


selectCaret : Html msg
selectCaret =
    Svg.svg
        [ SA.viewBox "0 0 8 5"
        , SA.width "8"
        , SA.height "5"
        , SA.class "select-caret"
        ]
        [ Svg.path [ SA.d "M1 0.8 L4 3.8 L7 0.8", SA.fill "none", SA.strokeWidth "1.1" ] [] ]


viewNeckCaption : Model -> Html Msg
viewNeckCaption model =
    case model.shown of
        Just shown ->
            let
                ( letter, accidental ) =
                    noteParts shown.midi

                positions =
                    exactPositions (currentTuning model) shown.midi
            in
            div [ A.class "neck-caption" ]
                [ span
                    [ A.classList
                        [ ( "neck-note", True ), ( "in-tune", shown.inTune ) ]
                    ]
                    [ text letter
                    , if accidental == Sharp then
                        sharpMarkSmall

                      else
                        text ""
                    , text (String.fromInt (octaveOf shown.midi))
                    ]
                , span [ A.class "neck-note-sub" ]
                    [ text
                        (if List.isEmpty positions then
                            " · off the fingerboard"

                         else
                            " · " ++ String.fromInt (List.length positions) ++ positionsWord positions
                        )
                    ]
                ]

        Nothing ->
            div [ A.class "neck-caption" ]
                [ span [ A.class "listening" ] [ text "play a note" ] ]


positionsWord : List a -> String
positionsWord positions =
    if List.length positions == 1 then
        " position"

    else
        " positions"


exactPositions : Tuning -> Int -> List ( Int, Int )
exactPositions tuning midi =
    displayStrings tuning
        |> List.indexedMap (\i open -> ( i, midi - open ))
        |> List.filter (\( _, fret ) -> fret >= 0 && fret <= 12)


echoPositions : Tuning -> Int -> List ( Int, Int )
echoPositions tuning midi =
    [ -36, -24, -12, 12, 24, 36 ]
        |> List.concatMap (\delta -> exactPositions tuning (midi + delta))


{-| The neck as a luthier's measured plate: nut, twelve frets at true
proportional spacing, six strings of graded weight, roman positions.
-}
viewNeck : Model -> Html Msg
viewNeck model =
    let
        nutX =
            38.0

        neckW =
            280.0

        fretX n =
            nutX + neckW * (1 - 2 ^ (-(toFloat n) / 12)) / 0.5

        spaceX n =
            if n == 0 then
                nutX - 9

            else
                (fretX (n - 1) + fretX n) / 2

        stringY i =
            34 + toFloat i * 22

        tuning =
            currentTuning model

        inTune =
            model.shown |> Maybe.map .inTune |> Maybe.withDefault False

        exact =
            model.shown
                |> Maybe.map (.midi >> exactPositions tuning)
                |> Maybe.withDefault []

        echoes =
            model.shown
                |> Maybe.map (.midi >> echoPositions tuning)
                |> Maybe.withDefault []

        fretLines =
            List.range 1 12
                |> List.map
                    (\n ->
                        Svg.line
                            [ SA.x1 (String.fromFloat (fretX n))
                            , SA.x2 (String.fromFloat (fretX n))
                            , SA.y1 "28"
                            , SA.y2 "150"
                            , SA.class "fret-line"
                            ]
                            []
                    )

        nut =
            Svg.line
                [ SA.x1 (String.fromFloat nutX)
                , SA.x2 (String.fromFloat nutX)
                , SA.y1 "26"
                , SA.y2 "152"
                , SA.class "nut-line"
                ]
                []

        strings =
            displayStrings tuning
                |> List.indexedMap
                    (\i open ->
                        [ Svg.line
                            [ SA.x1 (String.fromFloat nutX)
                            , SA.x2 (String.fromFloat (nutX + neckW))
                            , SA.y1 (String.fromFloat (stringY i))
                            , SA.y2 (String.fromFloat (stringY i))
                            , SA.class "string-line"
                            , SA.strokeWidth (String.fromFloat (0.7 + toFloat i * 0.22))
                            ]
                            []
                        , stringLabel (stringY i) open
                        ]
                    )
                |> List.concat

        romans =
            [ ( 3, "III" ), ( 5, "V" ), ( 7, "VII" ), ( 9, "IX" ), ( 12, "XII" ) ]
                |> List.map
                    (\( n, numeral ) ->
                        Svg.text_
                            [ SA.x (String.fromFloat (spaceX n))
                            , SA.y "168"
                            , SA.textAnchor "middle"
                            , SA.class "roman-label"
                            ]
                            [ Svg.text numeral ]
                    )

        echoDots =
            echoes
                |> List.map
                    (\( i, fret ) ->
                        Svg.circle
                            [ SA.cx (String.fromFloat (spaceX fret))
                            , SA.cy (String.fromFloat (stringY i))
                            , SA.r "3.4"
                            , SA.class "echo-dot"
                            ]
                            []
                    )

        exactDots =
            exact
                |> List.map
                    (\( i, fret ) ->
                        Svg.ellipse
                            [ SA.cx (String.fromFloat (spaceX fret))
                            , SA.cy (String.fromFloat (stringY i))
                            , SA.rx "6.5"
                            , SA.ry "4.8"
                            , SA.transform
                                ("rotate(-14 "
                                    ++ String.fromFloat (spaceX fret)
                                    ++ " "
                                    ++ String.fromFloat (stringY i)
                                    ++ ")"
                                )
                            , SA.class
                                (if inTune then
                                    "exact-dot in-tune"

                                 else
                                    "exact-dot"
                                )
                            ]
                            []
                    )
    in
    div [ A.class "neck-wrap" ]
        [ Svg.svg
            [ SA.viewBox "0 0 320 176"
            , SA.class "neck"
            , SA.preserveAspectRatio "xMidYMid meet"
            ]
            (nut :: fretLines ++ strings ++ romans ++ echoDots ++ exactDots)
        ]



-- COLOPHON (reference pitch)


viewColophon : Model -> Html Msg
viewColophon model =
    let
        preset =
            presetAt model.refIndex
    in
    div [ A.class "colophon" ]
        [ div [ A.class "colophon-line" ]
            [ text
                ("A4 = "
                    ++ String.fromFloat preset.hz
                    ++ " Hz · "
                    ++ String.toUpper preset.era
                )
            ]
        , div [ A.class "colophon-note" ] [ text preset.note ]
        , div [ A.class "preset-row", A.attribute "role" "radiogroup", A.attribute "aria-label" "Reference pitch" ]
            (presets
                |> List.indexedMap
                    (\i p ->
                        button
                            [ A.classList
                                [ ( "preset", True )
                                , ( "selected", i == model.refIndex )
                                ]
                            , onClick (SetRef i)
                            , A.attribute "role" "radio"
                            , A.attribute "aria-checked"
                                (if i == model.refIndex then
                                    "true"

                                 else
                                    "false"
                                )
                            , A.title (p.era ++ " · key " ++ String.fromInt (i + 1))
                            ]
                            [ text (String.fromFloat p.hz) ]
                    )
            )
        , viewMicRow model
        ]


viewMicRow : Model -> Html Msg
viewMicRow model =
    case model.devices of
        [] ->
            text ""

        _ ->
            div [ A.class "mic-row" ]
                [ select
                    [ A.class "mic-select"
                    , A.title "Microphone"
                    , onInput SelectDevice
                    ]
                    (model.devices
                        |> List.map
                            (\d ->
                                option
                                    [ A.value d, A.selected (Just d == model.device) ]
                                    [ text d ]
                            )
                    )
                ]
