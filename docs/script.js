/* Lyra 2.0 landing page — constellation starfield, scroll reveal,
   and a live interactive night-mode preview. No dependencies. */
(function () {
  "use strict";

  var yearEl = document.getElementById("year");
  if (yearEl) yearEl.textContent = new Date().getFullYear();

  /* ---------- scroll reveal ---------- */
  var revealEls = document.querySelectorAll(".reveal");
  if ("IntersectionObserver" in window) {
    var io = new IntersectionObserver(function (entries) {
      entries.forEach(function (entry) {
        if (entry.isIntersecting) {
          entry.target.classList.add("visible");
          io.unobserve(entry.target);
        }
      });
    }, { threshold: 0.12 });
    revealEls.forEach(function (el) { io.observe(el); });
  } else {
    revealEls.forEach(function (el) { el.classList.add("visible"); });
  }

  /* ---------- hero starfield ---------- */
  var canvas = document.getElementById("stars");
  if (canvas && canvas.getContext) {
    var ctx = canvas.getContext("2d");
    var stars = [];
    var W = 0, H = 0;

    function resize() {
      var rect = canvas.parentElement.getBoundingClientRect();
      var dpr = Math.min(window.devicePixelRatio || 1, 2);
      W = rect.width; H = rect.height;
      canvas.width = W * dpr; canvas.height = H * dpr;
      ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
      seed();
    }

    function seed() {
      var count = Math.floor((W * H) / 16000);
      stars = [];
      for (var i = 0; i < count; i++) {
        stars.push({
          x: Math.random() * W,
          y: Math.random() * H,
          r: 0.6 + Math.random() * 1.4,
          a: 0.25 + Math.random() * 0.55,
          tw: 0.4 + Math.random() * 1.2,
          ph: Math.random() * Math.PI * 2
        });
      }
    }

    function frame(t) {
      ctx.clearRect(0, 0, W, H);
      var time = t / 1000;
      for (var i = 0; i < stars.length; i++) {
        for (var j = i + 1; j < stars.length; j++) {
          var dx = stars[i].x - stars[j].x;
          var dy = stars[i].y - stars[j].y;
          var d2 = dx * dx + dy * dy;
          if (d2 < 120 * 120) {
            var alpha = (1 - Math.sqrt(d2) / 120) * 0.10;
            ctx.strokeStyle = "rgba(255,255,255," + alpha.toFixed(3) + ")";
            ctx.lineWidth = 1;
            ctx.beginPath();
            ctx.moveTo(stars[i].x, stars[i].y);
            ctx.lineTo(stars[j].x, stars[j].y);
            ctx.stroke();
          }
        }
      }
      for (var k = 0; k < stars.length; k++) {
        var s = stars[k];
        var a = s.a * (0.7 + 0.3 * Math.sin(time * s.tw + s.ph));
        ctx.fillStyle = "rgba(255,255,255," + a.toFixed(3) + ")";
        ctx.beginPath();
        ctx.arc(s.x, s.y, s.r, 0, Math.PI * 2);
        ctx.fill();
      }
      requestAnimationFrame(frame);
    }

    var reduced = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    resize();
    window.addEventListener("resize", resize);
    if (!reduced) {
      requestAnimationFrame(frame);
    } else {
      frame(0);
    }
  }

  /* ---------- live night-mode preview ---------- */
  var preview = document.getElementById("preview");
  if (preview && preview.getContext) {
    var pctx = preview.getContext("2d");
    var PW = 960, PH = 560;
    var viz = "radial";
    var glow = "ambience";
    var startTime = performance.now();

    // Real synced lyrics for "All The Stars" (LRCLIB), word by word.
    var LINES = [
      "Love, let's talk about love",
      "This may be the night that my dreams might let me know",
      "All the stars are closer",
      "All the stars are closer",
      "This may be the night that my dreams might let me know"
    ];
    var LINE_MS = 4200;

    // Simulated spectrum: layered sines + a beat every ~0.55s.
    function bandLevel(i, count, t, beat) {
      var base = 0.32
        + 0.22 * Math.sin(t * 2.1 + i * 0.55)
        + 0.14 * Math.sin(t * 3.7 + i * 0.21)
        + 0.10 * Math.sin(t * 0.9 + i * 1.3);
      var low = 1 - i / count; // bass is louder
      return Math.max(0.04, Math.min(1, (base * (0.55 + 0.45 * low)) * (1 + beat * 0.5)));
    }
    function beatPulse(t) {
      var phase = (t % 0.55) / 0.55;
      return Math.pow(1 - phase, 2.2);
    }

    function drawAmbience(t, beat) {
      var breathe = 0.85 + 0.3 * beat;
      var washes = [
        { x: PW * 0.08, y: PH * 0.10, r: 300, c: "125,211,252" },
        { x: PW * 0.92, y: PH * 0.12, r: 280, c: "196,181,253" },
        { x: PW * 0.10, y: PH * 0.92, r: 260, c: "253,164,175" },
        { x: PW * 0.90, y: PH * 0.90, r: 290, c: "125,211,252" }
      ];
      washes.forEach(function (w) {
        var g = pctx.createRadialGradient(w.x, w.y, 0, w.x, w.y, w.r);
        g.addColorStop(0, "rgba(" + w.c + "," + (0.34 * breathe).toFixed(3) + ")");
        g.addColorStop(1, "rgba(" + w.c + ",0)");
        pctx.fillStyle = g;
        pctx.fillRect(0, 0, PW, PH);
      });
    }

    function drawEdgeGlow(t, beat, hueCycle) {
      var inset = 5;
      var layers = [
        { w: 26, a: 0.05 }, { w: 18, a: 0.09 }, { w: 10, a: 0.16 },
        { w: 5, a: 0.32 }, { w: 2, a: 0.75 }
      ];
      layers.forEach(function (layer, li) {
        var alpha = layer.a * (hueCycle ? 1 : (1 + beat * 0.7));
        var color;
        if (hueCycle) {
          var hue = (t / 20 + li * 0.08) % 1;
          color = "hsla(" + Math.round(hue * 360) + ",75%,70%," + alpha.toFixed(3) + ")";
        } else {
          color = "rgba(255,255,255," + Math.min(1, alpha).toFixed(3) + ")";
        }
        pctx.strokeStyle = color;
        pctx.lineWidth = layer.w;
        roundRect(inset, inset, PW - inset * 2, PH - inset * 2, 26);
        pctx.stroke();
      });
    }

    function roundRect(x, y, w, h, r) {
      pctx.beginPath();
      pctx.moveTo(x + r, y);
      pctx.arcTo(x + w, y, x + w, y + h, r);
      pctx.arcTo(x + w, y + h, x, y + h, r);
      pctx.arcTo(x, y + h, x, y, r);
      pctx.arcTo(x, y, x + w, y, r);
      pctx.closePath();
    }

    function drawClock(now) {
      var d = new Date(now);
      var days = ["Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"];
      var months = ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"];
      var dateStr = days[d.getDay()] + " " + d.getDate() + " " + months[d.getMonth()];
      var hh = String(d.getHours()).padStart(2, "0");
      var mm = String(d.getMinutes()).padStart(2, "0");
      pctx.textAlign = "center";
      pctx.fillStyle = "rgba(255,255,255,0.65)";
      pctx.font = "500 15px -apple-system, Helvetica, Arial, sans-serif";
      pctx.fillText(dateStr, PW / 2, 52);
      pctx.fillStyle = "#fff";
      pctx.font = "100 74px -apple-system, Helvetica, Arial, sans-serif";
      pctx.fillText(hh + ":" + mm, PW / 2, 128);
    }

    function drawVisualizer(t, beat) {
      var cx = PW / 2, cy = 300, R = 82;
      if (viz === "radial" || viz === "circle") {
        var count = viz === "radial" ? 90 : 72;
        var sweep = viz === "radial" ? 300 : 360;
        var startAngle = viz === "radial" ? -90 - sweep / 2 : -90;
        for (var i = 0; i < count; i++) {
          var level = bandLevel(i, count, t, beat);
          var angle = (startAngle + sweep * i / (count - 1)) * Math.PI / 180;
          var inner = R;
          var outer = R + 5 + level * R * 0.55;
          pctx.strokeStyle = "rgba(255,255,255," + (0.25 + 0.75 * level).toFixed(3) + ")";
          pctx.lineWidth = 1.5;
          pctx.beginPath();
          pctx.moveTo(cx + Math.cos(angle) * inner, cy + Math.sin(angle) * inner);
          pctx.lineTo(cx + Math.cos(angle) * outer, cy + Math.sin(angle) * outer);
          pctx.stroke();
        }
        pctx.strokeStyle = "rgba(255,255,255,0.12)";
        pctx.lineWidth = 1;
        pctx.beginPath();
        pctx.arc(cx, cy, R, 0, Math.PI * 2);
        pctx.stroke();
      } else if (viz === "bars") {
        var n = 48, gap = 4, bw = (PW * 0.7 - gap * (n - 1)) / n;
        var x0 = (PW - PW * 0.7) / 2, baseY = 392;
        for (var b = 0; b < n; b++) {
          var lv = bandLevel(b, n, t, beat);
          var h = Math.max(4, lv * 90);
          pctx.fillStyle = "rgba(255,255,255," + (0.3 + 0.7 * lv).toFixed(3) + ")";
          pctx.fillRect(x0 + b * (bw + gap), baseY - h, bw, h);
        }
      } else if (viz === "wave") {
        var pts = 64, amp = 52;
        pctx.strokeStyle = "rgba(255,255,255,0.9)";
        pctx.lineWidth = 2;
        pctx.beginPath();
        for (var w = 0; w <= pts; w++) {
          var frac = w / pts;
          var bi = Math.floor(frac * 47);
          var lvl = bandLevel(bi, 48, t, beat);
          var ripple = 0.12 * Math.sin(t * 2.2 + w * 0.4);
          var off = lvl * amp + ripple * amp;
          var x = PW * 0.15 + frac * PW * 0.7;
          if (w === 0) pctx.moveTo(x, cy - off);
          else pctx.lineTo(x, cy - off);
        }
        pctx.stroke();
        pctx.beginPath();
        for (var w2 = 0; w2 <= pts; w2++) {
          var frac2 = w2 / pts;
          var bi2 = Math.floor(frac2 * 47);
          var lvl2 = bandLevel(bi2, 48, t, beat);
          var ripple2 = 0.12 * Math.sin(t * 2.2 + w2 * 0.4);
          var off2 = lvl2 * amp + ripple2 * amp;
          var x2 = PW * 0.15 + frac2 * PW * 0.7;
          if (w2 === 0) pctx.moveTo(x2, cy + off2);
          else pctx.lineTo(x2, cy + off2);
        }
        pctx.stroke();
      } else if (viz === "particles") {
        for (var p = 0; p < 56; p++) {
          var seed = (p * 2654435761 % 1000) / 1000;
          var ang = seed * Math.PI * 2 + t * 0.12 * (seed > 0.5 ? 1 : -1);
          var orbit = 0.25 + 0.65 * seed;
          var lv3 = bandLevel(p, 48, t, beat);
          var rad = 150 * orbit * (1 + 0.15 * beat);
          var px = cx + Math.cos(ang) * rad;
          var py = cy + Math.sin(ang) * rad * 0.85;
          var sz = 2 + 7 * lv3;
          pctx.fillStyle = "rgba(255,255,255," + (0.25 + 0.75 * lv3).toFixed(3) + ")";
          pctx.beginPath();
          pctx.arc(px, py, sz / 2, 0, Math.PI * 2);
          pctx.fill();
        }
      }
    }

    function drawLyrics(elapsed) {
      var lineIndex = Math.floor(elapsed / LINE_MS) % LINES.length;
      var line = LINES[lineIndex];
      var words = line.split(" ");
      var wordMs = LINE_MS / words.length;
      var wordIndex = Math.min(words.length - 1, Math.floor((elapsed % LINE_MS) / wordMs));
      var y = 448;
      var smallFont = "15px -apple-system, Helvetica, Arial, sans-serif";
      // measure + centre the line
      pctx.font = smallFont;
      var widths = words.map(function (w) { return pctx.measureText(w).width + 8; });
      var gap = 30;
      var total = widths.reduce(function (a, b) { return a + b; }, 0) + gap * (words.length - 1);
      var x = PW / 2 - total / 2;
      var points = [];
      words.forEach(function (w, i) {
        var seed = (lineIndex * 7919 + i * 7919) % 1000 / 1000;
        var jy = (seed - 0.5) * 56;
        var yy = y + jy;
        if (i === wordIndex) yy = y + (yy - y) * 0.25;
        points.push({ x: x + widths[i] / 2, y: yy });
        x += widths[i] + gap;
      });
      // connecting lines
      for (var i = 0; i < points.length - 1; i++) {
        var near = Math.abs(i - wordIndex) <= 1;
        pctx.strokeStyle = "rgba(255,255,255," + (near ? 0.45 : 0.22) + ")";
        pctx.lineWidth = 1;
        pctx.beginPath();
        pctx.moveTo(points[i].x, points[i].y);
        pctx.lineTo(points[i + 1].x, points[i + 1].y);
        pctx.stroke();
      }
      // stars + words
      points.forEach(function (pt, i) {
        var isCurrent = i === wordIndex;
        pctx.fillStyle = "rgba(255,255,255," + (isCurrent ? 1 : 0.55) + ")";
        pctx.beginPath();
        pctx.arc(pt.x, pt.y, isCurrent ? 4 : 2, 0, Math.PI * 2);
        pctx.fill();
        pctx.textAlign = "center";
        if (isCurrent) {
          pctx.fillStyle = "rgba(125,211,252,0.22)";
          pctx.beginPath();
          pctx.arc(pt.x, pt.y, 10, 0, Math.PI * 2);
          pctx.fill();
          pctx.font = "600 26px -apple-system, Helvetica, Arial, sans-serif";
          pctx.fillStyle = "#fff";
          pctx.fillText(words[i], pt.x, pt.y - 24);
        } else {
          pctx.font = smallFont;
          pctx.fillStyle = "rgba(255,255,255,0.5)";
          pctx.fillText(words[i], pt.x, pt.y + 4);
        }
      });
      // next line preview
      var next = LINES[(lineIndex + 1) % LINES.length];
      pctx.font = "13px -apple-system, Helvetica, Arial, sans-serif";
      pctx.fillStyle = "rgba(255,255,255,0.28)";
      pctx.textAlign = "center";
      pctx.fillText(next, PW / 2, PH - 84);
    }

    function drawWidget(t) {
      var x = PW / 2 - 190, y = PH - 62, w = 380, h = 48;
      pctx.fillStyle = "rgba(255,255,255,0.08)";
      roundRect(x, y, w, h, 16);
      pctx.fill();
      pctx.strokeStyle = "rgba(255,255,255,0.14)";
      pctx.lineWidth = 1;
      roundRect(x, y, w, h, 16);
      pctx.stroke();
      // progress
      var prog = ((t % 32) / 32);
      pctx.fillStyle = "rgba(255,255,255,0.9)";
      pctx.fillRect(x + 16, y + h - 12, (w - 32) * prog, 3);
      pctx.textAlign = "left";
      pctx.fillStyle = "#fff";
      pctx.font = "600 13px -apple-system, Helvetica, Arial, sans-serif";
      pctx.fillText("All The Stars (with SZA)…", x + 16, y + 20);
      pctx.fillStyle = "rgba(255,255,255,0.6)";
      pctx.font = "12px -apple-system, Helvetica, Arial, sans-serif";
      pctx.fillText("Kendrick Lamar", x + 16, y + 36);
      pctx.textAlign = "right";
      pctx.fillStyle = "#fff";
      pctx.font = "13px -apple-system, Helvetica, Arial, sans-serif";
      pctx.fillText("⏮  ⏸  ⏭", x + w - 16, y + 28);
    }

    function previewFrame(now) {
      var t = (now - startTime) / 1000;
      var beat = beatPulse(t);
      pctx.fillStyle = "#000";
      pctx.fillRect(0, 0, PW, PH);
      if (glow === "ambience") drawAmbience(t, beat);
      if (glow === "edge") drawEdgeGlow(t, 0, false);
      if (glow === "beat") drawEdgeGlow(t, beat, false);
      if (glow === "rainbow") drawEdgeGlow(t, 0, true);
      drawClock(now);
      drawVisualizer(t, beat);
      drawLyrics(now - startTime);
      drawWidget(t);
      requestAnimationFrame(previewFrame);
    }

    // pill buttons switch the preview live
    document.querySelectorAll("[data-viz]").forEach(function (btn) {
      btn.addEventListener("click", function () {
        viz = btn.getAttribute("data-viz");
        document.querySelectorAll("[data-viz]").forEach(function (b) { b.classList.remove("active"); });
        btn.classList.add("active");
      });
    });
    document.querySelectorAll("[data-glow]").forEach(function (btn) {
      btn.addEventListener("click", function () {
        glow = btn.getAttribute("data-glow");
        document.querySelectorAll("[data-glow]").forEach(function (b) { b.classList.remove("active"); });
        btn.classList.add("active");
      });
    });

    var reducedMotion = window.matchMedia("(prefers-reduced-motion: reduce)").matches;
    if (!reducedMotion) {
      requestAnimationFrame(previewFrame);
    } else {
      previewFrame(startTime + 1000);
    }
  }
})();
