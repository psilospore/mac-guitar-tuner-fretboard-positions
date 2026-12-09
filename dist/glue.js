/* Boot the Elm app and bridge it to the Tauri audio engine.
   Outside Tauri (plain browser), a demo oscillator stands in for the mic. */
(function () {
  "use strict";

  var savedRef = localStorage.getItem("refHz");
  var savedTheme = localStorage.getItem("theme");
  var prefersDark = window.matchMedia("(prefers-color-scheme: dark)").matches;
  /* #dark / #light / #neck in the URL hash override saved state (testing). */
  var hash = window.location.hash.slice(1).split(",");
  var hashTheme = hash.indexOf("dark") >= 0 ? "dark" : hash.indexOf("light") >= 0 ? "light" : null;
  var theme = hashTheme || savedTheme || (prefersDark ? "dark" : "light");
  document.documentElement.dataset.theme = theme;

  var savedTunings = null;
  try {
    savedTunings = JSON.parse(localStorage.getItem("tunings") || "null");
  } catch (e) {
    savedTunings = null;
  }
  var tuningOverride = hash
    .filter(function (h) { return h.indexOf("tuning=") === 0; })
    .map(function (h) { return decodeURIComponent(h.slice(7)); })[0];

  var app = Elm.Main.init({
    node: document.getElementById("app"),
    flags: {
      refHz: savedRef ? parseFloat(savedRef) : null,
      theme: theme,
      mode: hash.indexOf("neck") >= 0 ? "neck" : "meter",
      tuning: tuningOverride || localStorage.getItem("tuning"),
      tunings: savedTunings
    }
  });

  app.ports.setTheme.subscribe(function (t) {
    document.documentElement.dataset.theme = t;
  });
  app.ports.persist.subscribe(function (pair) {
    localStorage.setItem(pair[0], pair[1]);
  });

  app.ports.selectDevice.subscribe(function (name) {
    if (window.__TAURI__) {
      window.__TAURI__.core.invoke("set_input_device", { name: name });
    }
  });

  if (window.__TAURI__) {
    window.__TAURI__.event.listen("pitch", function (e) {
      app.ports.pitchFrame.send(e.payload);
    });
    window.__TAURI__.event.listen("engine-error", function (e) {
      app.ports.engineError.send(e.payload);
    });
    window.__TAURI__.event.listen("devices", function (e) {
      app.ports.devicesIn.send(e.payload);
    });
    var savedDevice = localStorage.getItem("device");
    if (savedDevice) {
      window.__TAURI__.core.invoke("set_input_device", { name: savedDevice });
    }
  } else {
    runDemo();
  }

  /* A string being tuned up to pitch, then the next string. */
  function runDemo() {
    app.ports.devicesIn.send({
      all: ["MacBook Air Microphone", "USB Audio Interface"],
      current: "MacBook Air Microphone"
    });
    var targets = [82.41, 110.0, 146.83, 185.0, 196.0, 246.94, 329.63];
    var i = 0;
    var t = 0;
    var freq = targets[0] * 0.97;
    setInterval(function () {
      t += 1;
      if (t % 90 === 0) {
        i = (i + 1) % targets.length;
        freq = targets[i] * (i % 2 === 0 ? 0.97 : 1.03);
      }
      var target = targets[i];
      freq += (target - freq) * 0.055;
      var silent = t % 90 > 72;
      var wobble = (Math.random() - 0.5) * freq * 0.0006;
      app.ports.pitchFrame.send(
        silent
          ? { freq: null, clarity: 0, level: 0.001 }
          : { freq: freq + wobble, clarity: 0.95, level: 0.07 }
      );
    }, 66);
  }
})();
