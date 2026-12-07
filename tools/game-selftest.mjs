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
    createElement: () => ({ width: 0, height: 0, getContext: () => makeCtx() }),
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

  // randen lopen door: rechts eruit = links erin
  g.snake = [{ x: api.COLS - 1, y: 4 }, { x: api.COLS - 2, y: 4 }];
  g.dir = { x: 1, y: 0 }; g.next = { x: 1, y: 0 }; g.queue = [];
  api.tick();
  check("wrap rechts -> links", g.snake[0].x === 0 && g.state === "playing",
    `x=${g.snake[0].x} state=${g.state}`);

  // boven eruit = onder erin
  g.snake = [{ x: 3, y: 0 }, { x: 3, y: 1 }];
  g.dir = { x: 0, y: -1 }; g.next = { x: 0, y: -1 }; g.queue = [];
  api.tick();
  check("wrap boven -> onder", g.snake[0].y === api.ROWS - 1, `y=${g.snake[0].y}`);

  // zelf tegenkomen is nog steeds dood
  g.snake = [{ x: 5, y: 5 }, { x: 6, y: 5 }, { x: 6, y: 6 }, { x: 5, y: 6 }, { x: 4, y: 6 }];
  g.dir = { x: 1, y: 0 }; g.next = { x: 1, y: 0 }; g.queue = [];
  api.tick();
  check("zelf geraakt -> game over", g.state === "over", g.state);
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
  check("bal wacht op de automaat", !s.ball.alive && s.ready > 0, `ready=${s.ready.toFixed(2)}`);
  for (let i = 0; i < 90; i++) api.update(1 / 60);
  check("kast schiet zelf af", s.ball.alive && s.ball.y < 800, `y=${s.ball.y.toFixed(0)} vy=${s.ball.vy.toFixed(0)}`);
  let minY = 1e9, score0 = s.score;
  for (let i = 0; i < 60 * 12; i++) {
    api.update(1 / 60);
    if (s.ball.alive) minY = Math.min(minY, s.ball.y);
  }
  check("bal ging omhoog", minY < 600, `minY=${minY.toFixed(0)}`);
  check("geen NaN in de bal", Number.isFinite(s.ball.x) && Number.isFinite(s.ball.y));
  check("punten gescoord of bal verloren", s.score > score0 || s.balls < 3, `score=${s.score} balls=${s.balls}`);

  // de gesimuleerde bal heeft onderweg zelf al bumpers geraakt, dus begin
  // met een schone multiplier in plaats van te hopen dat hij nog op x1 staat
  s.mult = 1;
  s.hits = 0;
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
    ["game", "startGame", "startHole", "beginTurn", "update", "startCharge", "shoot",
     "HOLES", "ROOM", "activePlayer", "finishRound", "waterAt", "ferryRect", "integrate"]);
  const g = api.game;

  api.startGame(1);
  check("1 speler -> hole 1, aim", g.state === "aim" && g.holeIdx === 0, `${g.state} ${g.holeIdx}`);

  api.startCharge();
  check("laden gestart", g.state === "charge");
  for (let i = 0; i < 30; i++) api.update(1 / 60);
  const power = g.power;
  check("krachtmeter loopt", power > 0.05 && power <= 1, power.toFixed(2));

  api.shoot();
  check("geslagen", g.state === "moving" && api.activePlayer().strokes === 1,
    `${g.state} strokes=${api.activePlayer().strokes}`);
  check("snelheid volgens kracht",
    Math.abs(Math.hypot(g.ball.vx, g.ball.vy) - 1500 * power) < 2,
    Math.hypot(g.ball.vx, g.ball.vy).toFixed(0));
  check("schot-effecten", g.rings.length === 1 && g.particles.length > 5,
    `rings=${g.rings.length} particles=${g.particles.length}`);

  let frames = 0;
  while (g.state === "moving" && frames < 60 * 20) { api.update(1 / 60); frames++; }
  check("bal stopt of zinkt", g.state === "aim" || g.state === "sunk", `${g.state} na ${frames} frames`);

  // in het gaatje rollen
  const h = api.HOLES[0];
  g.ball = { x: h.hole.x - 6, y: h.hole.y, vx: 0, vy: 0, moving: true };
  g.state = "moving";
  api.update(1 / 60);
  check("bal zinkt", g.state === "sunk" && g.sunk === true, g.state);
  check("score per speler bijgehouden", g.players[0].scores[0] === 1,
    JSON.stringify(g.players[0].scores));

  // single player: na het gaatje volgt meteen holeEnd
  g.sunkAt = -100;
  api.update(1 / 60);
  check("holeEnd na laatste speler", g.state === "holeEnd", g.state);

  // multiplayer: spelers om de beurt, eigen slagen
  api.startGame(2);
  check("2 spelers actief", g.players.filter((p) => p.active).length === 2);
  g.ball = { x: api.HOLES[0].hole.x - 6, y: api.HOLES[0].hole.y, vx: 0, vy: 0, moving: true };
  g.state = "moving";
  api.update(1 / 60);
  check("speler 1 klaar (0 slagen: bal lag al in de hole)", g.players[0].scores[0] === 0,
    JSON.stringify(g.players[0].scores));
  g.sunkAt = -100;
  api.update(1 / 60);
  check("nu speler 2 aan de beurt", g.turn === 1 && g.state === "aim", `turn=${g.turn} state=${g.state}`);
  check("speler 2 begint op 0 slagen", api.activePlayer().strokes === 0);

  // speler 2 slaat 3 keer en zinkt
  api.activePlayer().strokes = 2;
  g.ball = { x: api.HOLES[0].hole.x - 6, y: api.HOLES[0].hole.y, vx: 0, vy: 0, moving: true };
  g.state = "moving";
  api.update(1 / 60);
  check("speler 2 eigen score", g.players[1].scores[0] === 2, JSON.stringify(g.players[1].scores));
  g.sunkAt = -100;
  api.update(1 / 60);
  check("holeEnd met winnaar", g.state === "holeEnd" && g.holeWinner === 0,
    `state=${g.state} winner=${g.holeWinner}`);

  // einde ronde: scores en winnaar
  g.state = "holeEnd";
  g.holeIdx = api.HOLES.length - 1;
  g.players[0].scores = [1, 2, 2, 3, 4];
  g.players[1].scores = [2, 2, 3, 3, 5];
  g.sunkAt = -100;
  api.update(1 / 60);
  check("ronde klaar", g.state === "done", g.state);
  check("winnaar = speler 1", g.winners.length === 1 && g.winners[0] === 0,
    JSON.stringify(g.winners));

  // single player record
  api.startGame(1);
  g.players[0].scores = [1, 1, 2, 2, 2];
  g.state = "holeEnd";
  g.holeIdx = api.HOLES.length - 1;
  g.sunkAt = -100;
  api.update(1 / 60);
  check("record opgeslagen", ls.getItem("cbs-minigolf-best") === "8",
    ls.getItem("cbs-minigolf-best"));

  // ---- bruggen, water en de absurde holes ----
  const h6 = api.HOLES[5];
  api.startGame(1);
  api.startHole(5);
  check("hole 6: water en bruggen", h6.water.length > 0 && h6.bridges.length > 0,
    `${(h6.water || []).length} water / ${(h6.bridges || []).length} bruggen`);
  check("tee staat droog", !api.waterAt(h6, h6.tee.x, h6.tee.y));
  check("hole staat droog", !api.waterAt(h6, h6.hole.x, h6.hole.y));
  check("brug is droog", !api.waterAt(h6, h6.bridges[1].x + 20, h6.bridges[1].y + 20));
  check("kanaal ernaast is nat", api.waterAt(h6, h6.water[0].x + 20, 500));

  // bal in het water -> plons, strafslag, terug naar de laatste droge plek
  g.state = "moving";
  g.lastDry = { x: h6.tee.x, y: h6.tee.y };
  g.ball = { x: h6.water[0].x + 20, y: 500, vx: 260, vy: 0, moving: true };
  const strokes0 = api.activePlayer().strokes;
  api.update(1 / 60);
  check("plons -> strafslag", api.activePlayer().strokes === strokes0 + 1,
    `strokes ${strokes0}->${api.activePlayer().strokes}`);
  check("plons -> terug op de kant", g.state === "aim" && Math.abs(g.ball.x - h6.tee.x) < 3 &&
    Math.abs(g.ball.y - h6.tee.y) < 3, `${g.state} ${g.ball.x.toFixed(0)},${g.ball.y.toFixed(0)}`);
  check("plons -> melding", !!g.toast, g.toast && g.toast.text);

  // over de brug rollen is veilig
  g.state = "moving";
  g.lastDry = { x: h6.bridges[1].x + 20, y: h6.bridges[1].y + 40 };
  g.ball = { x: h6.bridges[1].x + 30, y: h6.bridges[1].y + 40, vx: 120, vy: 0, moving: true };
  const strokes1 = api.activePlayer().strokes;
  for (let i = 0; i < 10; i++) api.update(1 / 60);
  check("brug over is veilig", api.activePlayer().strokes === strokes1, api.activePlayer().strokes);

  // portaal op hole 8: in A eruit, bij B eruit
  const h8 = api.HOLES[7];
  const portal = h8.obstacles.find((o) => o.type === "portal");
  api.startHole(7);
  g.portalCool = 0;
  g.state = "moving";
  g.ball = { x: portal.ax, y: portal.ay, vx: 120, vy: 0, moving: true };
  api.integrate(g.ball, h8, 1 / 60);
  check("portaal teleporteert", Math.abs(g.ball.x - portal.bx) < 6 &&
    Math.abs(g.ball.y - (portal.by + portal.r + 14)) < 6,
    `${g.ball.x.toFixed(0)},${g.ball.y.toFixed(0)}`);

  // pontje vaart heen en weer en blijft over de vijver
  const h7 = api.HOLES[6];
  const ferry = h7.obstacles.find((o) => o.type === "ferry");
  const r1 = api.ferryRect(ferry);
  g.t += 1.3;
  const r2 = api.ferryRect(ferry);
  check("pontje beweegt", Math.abs(r1.y - r2.y) > 20, `${r1.y.toFixed(0)} -> ${r2.y.toFixed(0)}`);

  // elk gaatje: tee en hole liggen droog en binnen de baan
  let holesOk = true;
  api.HOLES.forEach((h, i) => {
    const R = api.ROOM;
    for (const p of [h.tee, h.hole]) {
      if (p.x < R.x || p.x > R.x + R.w || p.y < R.y || p.y > R.y + R.h) holesOk = false;
    }
    if (api.waterAt(h, h.tee.x, h.tee.y) || api.waterAt(h, h.hole.x, h.hole.y)) holesOk = false;
  });
  check(`${api.HOLES.length} holes: tee en hole droog en in de baan`, holesOk);
}
