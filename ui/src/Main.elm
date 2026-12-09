port module Main exposing (main)

{-| Tiny Tuner — an engraved urtext page that listens.

The cents meter is a five-line staff: the detected pitch rides it as a
notehead, sharp floating above the center line, flat sinking below.

-}

import Browser
import Browser.Events
import Html exposing (Html, button, div, main_, option, select, span, text)
import Html.Attributes as A
import Html.Events exposing (onClick, onInput)
import Json.Decode as D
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
    }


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


handleKey : String -> Model -> ( Model, Cmd Msg )
handleKey key model =
    case key of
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


guitarStrings : List ( String, Int )
guitarStrings =
    -- display top-to-bottom: treble e down to bass E (standard chart order)
    [ ( "e", 64 ), ( "B", 59 ), ( "G", 55 ), ( "D", 50 ), ( "A", 45 ), ( "E", 40 ) ]


viewNeckPage : Model -> Html Msg
viewNeckPage model =
    div [ A.class "body" ]
        [ viewNeckCaption model
        , viewNeck model
        ]


viewNeckCaption : Model -> Html Msg
viewNeckCaption model =
    case model.shown of
        Just shown ->
            let
                ( letter, accidental ) =
                    noteParts shown.midi

                positions =
                    exactPositions shown.midi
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


exactPositions : Int -> List ( Int, Int )
exactPositions midi =
    guitarStrings
        |> List.indexedMap (\i ( _, open ) -> ( i, midi - open ))
        |> List.filter (\( _, fret ) -> fret >= 0 && fret <= 12)


echoPositions : Int -> List ( Int, Int )
echoPositions midi =
    [ -36, -24, -12, 12, 24, 36 ]
        |> List.concatMap (\delta -> exactPositions (midi + delta))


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
                nutX - 13

            else
                (fretX (n - 1) + fretX n) / 2

        stringY i =
            34 + toFloat i * 22

        inTune =
            model.shown |> Maybe.map .inTune |> Maybe.withDefault False

        exact =
            model.shown
                |> Maybe.map (.midi >> exactPositions)
                |> Maybe.withDefault []

        echoes =
            model.shown
                |> Maybe.map (.midi >> echoPositions)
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
            guitarStrings
                |> List.indexedMap
                    (\i ( label, _ ) ->
                        [ Svg.line
                            [ SA.x1 (String.fromFloat nutX)
                            , SA.x2 (String.fromFloat (nutX + neckW))
                            , SA.y1 (String.fromFloat (stringY i))
                            , SA.y2 (String.fromFloat (stringY i))
                            , SA.class "string-line"
                            , SA.strokeWidth (String.fromFloat (0.7 + toFloat i * 0.22))
                            ]
                            []
                        , Svg.text_
                            [ SA.x "12"
                            , SA.y (String.fromFloat (stringY i + 3.5))
                            , SA.textAnchor "middle"
                            , SA.class "string-label"
                            ]
                            [ Svg.text label ]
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
