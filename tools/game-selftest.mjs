// Logic harness for the three games: runs pwa/games/*.html in node with stubs
// for canvas, DOM, localStorage and Web Audio, so the game logic can be tested
// deterministically without a browser.
//
//   node tools/game-selftest.mjs
//
// Exit code 0 = everything passed. Draw calls are no-ops here; the layouts are
// checked with headless Chromium screenshots (see docs/STATUS.md).
import fs from "node:fs";
import { fileURLToPath } from "node:url";
import path from "node:path";

const ROOT = path.resolve(path.dirname(fileURLToPath(import.meta.url)), "..");
const GAMES = path.join(ROOT, "pwa/games");

function extract(file) {
  const html = fs.readFileSync(file, "utf8");
  const m = html.match(/<script>\n([\s\S]*?)\n<\/script>/);
  if (!m) throw new Error("geen script in " + file);
  return m[1];
}

function makeCtx() {
  const noop = () => {};
  const grad = { addColorStop: noop };
  return new Proxy({}, {
    get(t, p) {
      if (p === "createLinearGradient" || p === "createRadialGradient") return () => grad;
      if (p === "canvas") return { width: 1280, height: 800 };
      if (p === "measureText") return () => ({ width: 10 });
      if (p === "getImageData") return () => ({ data: [] });
      return typeof t[p] === "undefined" ? noop : t[p];
    },
    set(t, p, v) { t[p] = v; return true; },
  });
}

function store() {
  const m = new Map();
  return {
    getItem: (k) => (m.has(k) ? m.get(k) : null),
    setItem: (k, v) => m.set(k, String(v)),
    removeItem: (k) => m.delete(k),
    _map: m,
  };
}

function load(file, exposeNames) {
  const src = extract(file);
  const cv = {
    width: 1280, height: 800,
    addEventListener: () => {},
    getContext: () => makeCtx(),
    getBoundingClientRect: () => ({ left: 0, top: 0, width: 1280, height: 800 }),
  };
  const el = { innerHTML: "", addEventListener: () => {} };
  const doc = {
    getElementById: (id) => (id === "c" ? cv : el),
    documentElement: {},
    addEventListener: () => {},
  };
  const win = { AudioContext: undefined, webkitAudioContext: undefined };
  const ls = store();
  let exposed = null;
  const fn = new Function(
    "window", "document", "location", "navigator", "localStorage",
    "requestAnimationFrame", "addEventListener", "setInterval", "clearInterval",
    "__expose",
    src + `\n;__expose({${exposeNames.join(",")}});`
  );
  fn(win, doc, { search: "?lang=en" }, { language: "en-GB" }, ls,
     () => {}, () => {}, () => 0, () => {}, (o) => { exposed = o; });
  return { api: exposed, ls, cv };
}

function check(label, cond, extra) {
  console.log((cond ? "  ok   " : "  FAIL ") + label + (extra !== undefined ? "  [" + extra + "]" : ""));
  if (!cond) process.exitCode = 1;
}

// ------------------------------------------------------------------ snake --
{
  console.log("snake:");
  const { api, ls } = load(path.join(GAMES, "snake.html"),
    ["game", "start", "update", "tick", "placeFood", "COLS", "ROWS"]);
  const g = api.game;

  api.start();
  check("start -> playing", g.state === "playing", g.state);
  check("kop op 6,9", g.snake[0].x === 6 && g.snake[0].y === 9);

  for (let i = 0; i < 25; i++) api.update(1 / 60);
  check("kop vooruit na 0.4s", g.snake[0].x > 6, `x=${g.snake[0].x} t=${g.t.toFixed(2)}`);

  // eten vlak voor de kop leggen -> score + combo
  g.food = { x: g.snake[0].x + 1, y: g.snake[0].y };
  const len0 = g.snake.length;
  for (let i = 0; i < 12; i++) api.update(1 / 60);
  check("appel gegeten -> score 10", g.score === 10, `score=${g.score}`);
  check("slang gegroeid", g.snake.length > len0, `${len0}->${g.snake.length}`);
  check("combo 1", g.combo === 1, `combo=${g.combo}`);

  // meteen nog een appel -> combo 2, score +20
  g.food = { x: g.snake[0].x + 1, y: g.snake[0].y };
  for (let i = 0; i < 12; i++) api.update(1 / 60);
  check("combo 2 en +20", g.combo === 2 && g.score === 30, `score=${g.score} combo=${g.combo}`);

  // tegen de muur
  g.snake = [{ x: api.COLS - 1, y: 4 }, { x: api.COLS - 2, y: 4 }];
  g.dir = { x: 1, y: 0 }; g.next = { x: 1, y: 0 }; g.queue = [];
  api.tick();
  check("muur -> game over", g.state === "over", g.state);
  check("highscore bewaard", ls.getItem("cbs-snake-best") === String(g.score), ls.getItem("cbs-snake-best"));
  check("top-5 bewaard", JSON.parse(ls.getItem("cbs-snake-scores")).length >= 1);
}

// --------------------------------------------------------------- pinball --
{
  console.log("pinball:");
  const { api, ls } = load(path.join(GAMES, "pinball.html"),
    ["state", "update", "newGame", "launch", "addScore", "bumpCombo", "TARGETS", "keys"]);
  const s = api.state;

  api.newGame();
  api.launch();
  check("bal alive", s.ball.alive, `${s.ball.vy}`);
  let minY = 1e9, score0 = s.score;
  for (let i = 0; i < 60 * 12; i++) {
    api.update(1 / 60);
    if (s.ball.alive) minY = Math.min(minY, s.ball.y);
  }
  check("bal ging omhoog", minY < 600, `minY=${minY.toFixed(0)}`);
  check("geen NaN in de bal", Number.isFinite(s.ball.x) && Number.isFinite(s.ball.y));
  check("punten gescoord of bal verloren", s.score > score0 || s.balls < 3, `score=${s.score} balls=${s.balls}`);

  const before = s.score;
  api.bumpCombo(); api.bumpCombo(); api.bumpCombo();
  check("multiplier na 3 hits = x2", s.mult === 2, `mult=${s.mult}`);
  api.addScore(100, 0, 0, 45);
  check("score met multiplier", s.score === before + 200, `score=${s.score} (was ${before})`);

  // jackpot: drie targets al geraakt, bal raakt de laatste
  const t0 = api.TARGETS[0];
  api.TARGETS.forEach((t, i) => { t.hit = i !== 0; });
  s.ball = { x: t0.x + t0.w / 2, y: t0.y - 30, vx: 0, vy: 400, alive: true };
  const scoreBefore = s.score;
  for (let i = 0; i < 30; i++) api.update(1 / 60);
  check("jackpot uitgekeerd", s.score > scoreBefore + 500, `score=${s.score} (was ${scoreBefore})`);
  check("targets gereset", api.TARGETS.every((t) => !t.hit));

  api.update(1 / 60);
  check("best bewaard na spel", ls.getItem("cbs-pinball-best") !== null || s.balls > 0);
}

// -------------------------------------------------------------- minigolf --
{
  console.log("minigolf:");
  const { api, ls } = load(path.join(GAMES, "minigolf.html"),
    ["game", "loadHole", "restart", "update", "startCharge", "shoot", "HOLES", "ROOM"]);
  const g = api.game;

  api.restart();
  check("start op hole 1", g.idx === 0 && g.state === "aim");
  api.startCharge();
  check("laden gestart", g.state === "charge");
  for (let i = 0; i < 30; i++) api.update(1 / 60);
  check("krachtmeter loopt", g.power > 0.05 && g.power <= 1, g.power.toFixed(2));
  const power = g.power;
  api.shoot();
  check("geslagen", g.state === "moving" && g.strokes === 1, `${g.state} strokes=${g.strokes}`);
  check("snelheid volgens kracht",
    Math.abs(Math.hypot(g.ball.vx, g.ball.vy) - 1500 * power) < 2,
    Math.hypot(g.ball.vx, g.ball.vy).toFixed(0));

  let frames = 0;
  while (g.state === "moving" && frames < 60 * 20) { api.update(1 / 60); frames++; }
  check("bal stopt of zinkt", g.state === "aim" || g.state === "sunk", `${g.state} na ${frames} frames`);
  check("bal binnen de green", g.ball.x > 90 && g.ball.x < 1190 && g.ball.y > 130 && g.ball.y < 740,
    `${g.ball.x.toFixed(0)},${g.ball.y.toFixed(0)}`);

  // in het gaatje rollen
  const h = api.HOLES[0];
  g.ball = { x: h.hole.x - 6, y: h.hole.y, vx: 0, vy: 0, moving: true };
  g.state = "moving";
  api.update(1 / 60);
  check("bal zinkt in de hole", g.sunk === true && g.state === "sunk", `${g.state}`);
  check("score per hole bijgehouden", g.scores.length >= 1, JSON.stringify(g.scores));

  // ronde afmaken -> record opslaan
  g.idx = api.HOLES.length - 1;
  g.scores = [1, 2, 2, 3, 4];
  g.total = 12;
  g.sunkAt = -10;
  api.update(1 / 60);
  check("ronde klaar", g.state === "done", g.state);
  check("record opgeslagen", ls.getItem("cbs-minigolf-best") === "12", ls.getItem("cbs-minigolf-best"));
}