"use strict";
const byId = id => document.getElementById(id);
const canvas = byId("canvas");
const start = byId("start");
const choices = byId("choices");
const loading = byId("loading");
const fullscreen = byId("fullscreen");
const meter = byId("meter");
const retry = byId("retry");
const root = document.documentElement;
const touch = navigator.maxTouchPoints > 0 || matchMedia("(pointer:coarse)").matches;
const parts = [["touch-restored-0.bin", 18000000], ["touch-restored-1.bin", 18000000], ["touch-restored-2.bin", 1981676]];
function resizeCanvas() {
  const {width, height} = canvas.getBoundingClientRect();
  const ratio = Math.min(window.devicePixelRatio || 1, 1.5, Math.sqrt(1500000 / Math.max(1,width*height)));
  const w = Math.max(1,Math.round(width*ratio));
  const h = Math.max(1,Math.round(height*ratio));
  if (canvas.width !== w) canvas.width = w;
  if (canvas.height !== h) canvas.height = h;
}
new ResizeObserver(resizeCanvas).observe(canvas);
canvas.addEventListener("contextmenu", e => e.preventDefault());

const enter = root.requestFullscreen || root.webkitRequestFullscreen;
const leave = document.exitFullscreen || document.webkitExitFullscreen;
const expanded = () => document.fullscreenElement || document.webkitFullscreenElement;
function syncDisplay() {
  const label = expanded() ? "Свернуть" : "На весь экран";
  fullscreen.title = label;
  fullscreen.setAttribute("aria-label",label);
  fullscreen.setAttribute("aria-pressed",String(Boolean(expanded())));
  resizeCanvas();
}
fullscreen.hidden = !(enter && leave) || (document.fullscreenEnabled ?? document.webkitFullscreenEnabled) === false;
window.battleLabToggleFullscreen = async () => {
  try {
    if (expanded()) await leave.call(document);
    else if (enter) await enter.call(root);
  } catch {
    // Embedded and iOS browsers can limit fullscreen to the visible viewport.
    fullscreen.hidden = true;
  }
  syncDisplay();
  if (start.hidden) canvas.focus({preventScroll:true});
};
document.addEventListener("fullscreenchange",syncDisplay);
document.addEventListener("webkitfullscreenchange",syncDisplay);
fullscreen.addEventListener("click",window.battleLabToggleFullscreen);
retry.addEventListener("click",() => location.reload());

function showError(message) {
  start.hidden = false;
  byId("status").textContent = message;
  meter.hidden = true;
  retry.hidden = false;
}
async function loadGame() {
  const chunks = await Promise.all(parts.map(async ([name,length]) => {
    const response = await fetch("./" + name);
    if (!response.ok) throw new Error("Missing " + name);
    const data = await response.arrayBuffer();
    if (data.byteLength !== length) throw new Error("Incomplete " + name);
    return data;
  }));
  return new Blob(chunks).arrayBuffer();
}
async function play(mode) {
  if (choices.hidden) return;
  choices.hidden = true;
  for (const button of bosses) button.disabled = true;
  loading.hidden = false;
  byId("status").textContent = "Загружаем игру…";
  try {
    if (typeof Engine === "undefined") throw new Error("Godot loader unavailable");
    if (Engine.getMissingFeatures({threads:false}).length || typeof DecompressionStream === "undefined") {
      showError("Открой игру в обновлённом браузере с поддержкой WebGL 2.");
      return;
    }
    resizeCanvas();
    const pack = "arenas.pck";
    const flags = touch ? ["--touch-controls"] : [];
    if (mode !== "home") flags.push("--try-" + mode);
    const engine = new Engine({
      executable:"./walk", mainPack:"./"+pack, canvas, canvasResizePolicy:0,
      focusCanvas:true, args:[],
      onExit(code) {
        if (code) showError("Игра остановилась. Обнови страницу для повторного запуска.");
        else location.reload();
      }
    });
    await Promise.all([
      engine.init("./walk"),
      loadGame().then(buffer => engine.preloadFile(buffer,pack))
    ]);
    byId("status").textContent = mode === "home" ? "Открываем главное меню…" : "Загружаем арену…";
    await engine.start({args:["--main-pack",pack,"--",...flags]});
    start.hidden = true;
    canvas.focus({preventScroll:true});
  } catch(error) {
    console.error(error);
    showError("Не удалось загрузить игру. Проверь подключение и попробуй снова.");
  }
}

const shot = byId("shot");
const versions = document.querySelectorAll("[data-version]");
const angles = document.querySelectorAll("[data-angle]");
const bosses = document.querySelectorAll("[data-boss]");
const labels = new Map([
  ["brod","Выход из Тихого Брода"], ["lake","Чёрное озеро"],
  ["library","Библиотека"], ["lab","Подземная лаборатория"], ["ruins","Каменная плита"]
]);
const chosen = new URLSearchParams(location.search).get("boss");
let boss = labels.has(chosen) ? chosen : "brod";
let version = "final", angle = "34";
function pathFor(key, variant, pitch) {
  if (key === "ruins" && variant === "final" && pitch === "34") return "./spelling-34.jpg";
  const still = variant === "before" ? "before" : variant === "previous" || key === "ruins" ? "final" : "third";
  return "./" + still + "-" + (key === "ruins" ? "" : key+"-") + pitch + ".jpg";
}
function updateShot() {
  shot.src = pathFor(boss, version, angle);
  shot.alt = labels.get(boss) + ". " + (version === "final" ? "Новая" : version === "previous" ? "Предыдущая" : "Исходная") +
    " диорама. " + (angle === "15" ? "Заставка, вид под углом 15°" : "Бой, вид под углом 34°");
  for (const el of versions) el.setAttribute("aria-pressed", String(el.dataset.version === version));
  for (const el of angles) el.setAttribute("aria-pressed", String(el.dataset.angle === angle));
}
function selectBoss(key) {
  boss = key;
  if (boss === "ruins" && version === "previous") version = "final";
  for (const el of versions) el.hidden = el.dataset.version === "previous" && boss === "ruins";
  byId("place").textContent = labels.get(boss);
  for (const el of bosses) el.setAttribute("aria-pressed",String(el.dataset.boss === boss));
  canvas.setAttribute("aria-label", "Пробный бой · " + labels.get(boss));
  updateShot();
  // Prefetch only the matching angle for instant A/B switching on a phone.
  const next = new Image();
  next.src = pathFor(boss,version === "final" ? (boss === "ruins" ? "before" : "previous") : "final",angle);
}
for (const el of versions) el.addEventListener("click", () => {version = el.dataset.version; updateShot()});
for (const el of angles) el.addEventListener("click", () => {angle = el.dataset.angle; updateShot()});
for (const el of bosses) el.addEventListener("click", () => {
  selectBoss(el.dataset.boss);
  const url = new URL(location.href);
  url.searchParams.set("boss", boss);
  history.replaceState(null,"",url);
});
byId("launch").addEventListener("click",() => play(boss));
if (chosen && !new URLSearchParams(location.search).has("menu")) {
  selectBoss(boss);
} else {
  start.setAttribute("data-menu","true");
  byId("place").textContent = "Главное меню";
  canvas.setAttribute("aria-label","Буквенный рыцарь");
  play("home");
}
