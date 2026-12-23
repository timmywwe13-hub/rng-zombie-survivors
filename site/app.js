/* RNG Zombie Survivors — landing page behaviour */
document.documentElement.classList.add('js');
(function () {
'use strict';

var reduce = window.matchMedia('(prefers-reduced-motion: reduce)').matches;
function safe(fn) { try { fn(); } catch (e) { if (window.console) console.warn('[site]', e); } }
var D = window.RNG_DATA || { cards: {}, synergies: [], rarity: { names: [], colors: [], power: [], weights: [], luck: [] } };

/* ---------------------------------------------------------------- helpers */
function el(tag, cls, html) {
  var n = document.createElement(tag);
  if (cls) n.className = cls;
  if (html != null) n.innerHTML = html;
  return n;
}
function num(v) {
  var r = Math.round(v * 100) / 100;
  return String(r % 1 === 0 ? r.toFixed(0) : (r % 0.1 === 0 ? r.toFixed(1) : r));
}

/* ---------------------------------------------------------------- particles */
safe(function particles() {
  var c = document.getElementById('field');
  if (!c || reduce) { if (c) c.style.display = 'none'; return; }
  var ctx = c.getContext('2d');
  var w = 0, h = 0, dpr = Math.min(window.devicePixelRatio || 1, 2), parts = [], raf = null, visible = true;

  function size() {
    w = window.innerWidth;
    h = window.innerHeight;
    c.style.width = w + 'px';
    c.style.height = h + 'px';
    c.width = w * dpr; c.height = h * dpr;
    ctx.setTransform(dpr, 0, 0, dpr, 0, 0);
  }
  function seed() {
    var n = Math.min(104, Math.round(window.innerWidth / 14));
    parts = [];
    for (var i = 0; i < n; i++) parts.push(mk(true));
  }
  function mk(anywhere) {
    var roll = Math.random();
    var kind = roll < 0.5 ? 'snow' : (roll < 0.86 ? 'ember' : 'gold');
    return {
      x: Math.random() * w,
      y: anywhere ? Math.random() * h : (kind === 'snow' ? -12 : h + 12),
      r: kind === 'snow' ? Math.random() * 1.5 + 0.5 : Math.random() * 1.4 + 0.5,
      vy: kind === 'snow' ? (Math.random() * 0.42 + 0.12) : -(Math.random() * 0.24 + 0.06),
      vx: (Math.random() - 0.5) * 0.18,
      a: kind === 'snow' ? Math.random() * 0.5 + 0.18 : Math.random() * 0.4 + 0.12,
      k: kind
    };
  }
  var TINT = { snow: '232,245,255', ember: '201,245,106', gold: '255,207,107' };
  function tick() {
    ctx.clearRect(0, 0, w, h);
    for (var i = 0; i < parts.length; i++) {
      var p = parts[i];
      p.y += p.vy; p.x += p.vx + Math.sin((p.y + i * 40) / 130) * 0.16;
      if (p.y < -14 || p.y > h + 14) parts[i] = mk(false);
      ctx.beginPath();
      ctx.arc(p.x, p.y, p.r, 0, 6.2832);
      ctx.fillStyle = 'rgba(' + TINT[p.k] + ',' + p.a + ')';
      ctx.fill();
    }
    raf = requestAnimationFrame(tick);
  }
  size(); seed(); tick();
  window.addEventListener('resize', function () { size(); seed(); }, { passive: true });
  document.addEventListener('visibilitychange', function () {
    if (document.hidden) { cancelAnimationFrame(raf); raf = null; }
    else if (!raf) raf = requestAnimationFrame(tick);
  });
});

/* ---------------------------------------------------------------- string lights */
safe(function garland() {
  var g = document.getElementById('garland');
  if (!g) return;
  var COLORS = ['#ff4d6d', '#ffcf6b', '#9fe0ff', '#3ddc84', '#ffd9e0', '#ffcf6b', '#9fe0ff', '#ff4d6d'];
  function build() {
    [].slice.call(g.querySelectorAll('.bulb')).forEach(function (b) { b.remove(); });
    var w = g.clientWidth || window.innerWidth;
    var n = Math.max(8, Math.min(24, Math.round(w / 58)));
    for (var i = 0; i < n; i++) {
      var t = (i + 0.5) / n;
      var b = el('i', 'bulb');
      b.style.left = (t * 100) + '%';
      b.style.top = (2 + 76 * t * (1 - t)) + 'px';
      b.style.setProperty('--bc', COLORS[i % COLORS.length]);
      b.style.setProperty('--bd', (1.9 + (i % 6) * 0.38).toFixed(2) + 's');
      b.style.animationDelay = (-(i * 0.31) % 3).toFixed(2) + 's';
      g.appendChild(b);
    }
  }
  build();
  var rt;
  window.addEventListener('resize', function () { clearTimeout(rt); rt = setTimeout(build, 220); }, { passive: true });
});

/* ---------------------------------------------------------------- festive snowfall */
safe(function festSnow() {
  var host = document.querySelector('.fest');
  if (!host || reduce) return;
  var layer = el('div', 'snow-layer');
  host.appendChild(layer);
  var dist = (host.clientHeight || 700) + 40;
  var GLYPHS = ['❄', '❅', '❆', '•', '✦'];
  for (var i = 0; i < 22; i++) {
    var f = el('span', 'flake', GLYPHS[i % GLYPHS.length]);
    f.style.left = (Math.random() * 100) + '%';
    f.style.fontSize = (7 + Math.random() * 10).toFixed(1) + 'px';
    f.style.opacity = (0.18 + Math.random() * 0.4).toFixed(2);
    f.style.setProperty('--d', dist + 'px');
    f.style.animationDuration = (7 + Math.random() * 11).toFixed(1) + 's';
    f.style.animationDelay = (-Math.random() * 14).toFixed(1) + 's';
    layer.appendChild(f);
  }
});

/* ---------------------------------------------------------------- nav + progress */
safe(function chrome() {
  var nav = document.getElementById('nav'), bar = document.getElementById('scrollBar');
  var links = Array.prototype.slice.call(document.querySelectorAll('.links a'));
  var targets = links.map(function (a) { return document.querySelector(a.getAttribute('href')); });
  var ticking = false;
  function upd() {
    var y = window.scrollY || 0;
    nav.classList.toggle('is-stuck', y > 12);
    var max = document.documentElement.scrollHeight - window.innerHeight;
    bar.style.width = (max > 0 ? (y / max) * 100 : 0) + '%';
    var best = -1, mid = y + window.innerHeight * 0.32;
    for (var i = 0; i < targets.length; i++) {
      var t = targets[i];
      if (t && t.offsetTop <= mid) best = i;
    }
    links.forEach(function (a, i) { a.classList.toggle('is-active', i === best); });
    ticking = false;
  }
  window.addEventListener('scroll', function () {
    if (!ticking) { ticking = true; requestAnimationFrame(upd); }
  }, { passive: true });
  upd();
  var top = document.getElementById('toTop');
  if (top) top.addEventListener('click', function () { window.scrollTo({ top: 0, behavior: reduce ? 'auto' : 'smooth' }); });
});

/* ---------------------------------------------------------------- reveal */
var revealIO = null;
function observeReveals(nodes) {
  if (!nodes || !nodes.length) return;
  if (!('IntersectionObserver' in window) || reduce) {
    nodes.forEach(function (n) { n.classList.add('in'); });
    return;
  }
  if (!revealIO) {
    revealIO = new IntersectionObserver(function (entries) {
      entries.forEach(function (e, i) {
        if (e.isIntersecting) {
          e.target.style.transitionDelay = Math.min(i * 70, 260) + 'ms';
          e.target.classList.add('in');
          revealIO.unobserve(e.target);
        }
      });
    }, { rootMargin: '0px 0px -8% 0px', threshold: 0.12 });
  }
  nodes.forEach(function (n) { revealIO.observe(n); });
}
safe(function reveal() {
  observeReveals(document.querySelectorAll('.reveal'));
  // Safety net: never leave content invisible if the observer misfires.
  setTimeout(function () {
    document.querySelectorAll('.reveal:not(.in)').forEach(function (n) {
      if (n.getBoundingClientRect().top < window.innerHeight) n.classList.add('in');
    });
  }, 1400);
  window.addEventListener('pagehide', function () {
    document.querySelectorAll('.reveal:not(.in)').forEach(function (n) { n.classList.add('in'); });
  });
});

/* ---------------------------------------------------------------- counters */
safe(function counters() {
  var nodes = document.querySelectorAll('.count');
  if (!('IntersectionObserver' in window)) { nodes.forEach(function (n) { n.textContent = n.dataset.to; }); return; }
  var io = new IntersectionObserver(function (es) {
    es.forEach(function (e) {
      if (!e.isIntersecting) return;
      var n = e.target, to = +n.dataset.to, t0 = null;
      io.unobserve(n);
      if (reduce) { n.textContent = to; return; }
      n.textContent = '0';
      (function step(ts) {
        if (!t0) t0 = ts;
        var k = Math.min((ts - t0) / 1100, 1);
        n.textContent = Math.round(to * (1 - Math.pow(1 - k, 3)));
        if (k < 1) requestAnimationFrame(step);
      })(performance.now());
    });
  }, { threshold: 0.6 });
  nodes.forEach(function (n) { io.observe(n); });
});

/* ---------------------------------------------------------------- hero tilt */
safe(function tilt() {
  var stage = document.getElementById('stage'), screen = document.getElementById('screen');
  if (!stage || !screen || reduce || matchMedia('(hover: none)').matches) return;
  var chips = stage.querySelectorAll('.chip'), raf = null, mx = 0, my = 0;
  stage.addEventListener('pointermove', function (e) {
    var r = stage.getBoundingClientRect();
    mx = (e.clientX - r.left) / r.width - 0.5;
    my = (e.clientY - r.top) / r.height - 0.5;
    if (!raf) raf = requestAnimationFrame(draw);
  });
  stage.addEventListener('pointerleave', function () {
    mx = 0; my = 0;
    if (!raf) raf = requestAnimationFrame(draw);
  });
  function draw() {
    raf = null;
    screen.style.transform = 'perspective(1200px) rotateY(' + (mx * 7) + 'deg) rotateX(' + (-my * 5) + 'deg) translateZ(0)';
    chips.forEach(function (c) {
      var d = +c.dataset.depth || 20;
      c.style.transform = 'translate3d(' + (-mx * d) + 'px,' + (-my * d) + 'px,0)';
    });
  }
});

/* ---------------------------------------------------------------- icons */
var GLYPH = {
  damage: '➤', fire: '✹', projectile: '⁂', pierce: '⌁', crit: '✦', speed: '»', range: '◎',
  hp: '♥', regen: '✚', boots: '⏤', magnet: '⊙', xp: '▲', luck: '✧', armor: '⛨', explosion: '✷',
  ricochet: '↯', lifesteal: '✜', slow: '❄', burn: '✹', chain: '⚡', revive: '↺', orbit: '◍',
  shockwave: '◉', soul: '✺', candy: '⌇', snow: '❅', bell: '✢', gift: '✦', star: '★',
  blood: '❖', moon: '☾'
};
var PCT = {
  damage_pct: 1, fire_rate_pct: 1, range_pct: 1, bullet_speed_pct: 1, move_speed_pct: 1,
  xp_gain_pct: 1, soul_gain_pct: 1, crit_chance_add: 1, crit_mult_add: 1, slow_add: 1, damage_reduction_add: 1
};
var LABEL = {
  damage_add: 'damage', damage_pct: 'damage', fire_rate_pct: 'fire rate', projectile_add: 'projectile',
  pierce_add: 'pierce', sunder_add: 'sunder', crit_chance_add: 'crit chance', crit_mult_add: 'crit damage',
  bullet_speed_pct: 'bullet speed', range_pct: 'range', max_hp_add: 'max HP', regen_add: 'HP/sec',
  move_speed_pct: 'move speed', pickup_radius_add: 'pickup radius', xp_gain_pct: 'XP gain', luck_add: 'Luck',
  armor_add: 'Armor', explosive_add: 'explosion power', ricochet_add: 'ricochet', lifesteal_add: 'HP per kill',
  slow_add: 'slow', burn_add: 'burn/sec', chain_add: 'chain rate', second_wind_add: 'revive', orbit_add: 'orbit blade',
  shockwave_add: 'shockwave power', cluster_add: 'bomblet', cryo_add: 'cryo', shield_add: 'shield',
  soul_gain_pct: 'Souls', damage_reduction_add: 'damage reduction',
  evolve_inferno: 'INFERNO', evolve_sawblade: 'SAWBLADE', evolve_railgun: 'RAILGUN', evolve_storm: 'STORM'
};

function effectLines(effects, power) {
  var out = [];
  Object.keys(effects).forEach(function (k) {
    if (k.indexOf('evolve_') === 0) return;
    var v = effects[k] * power;
    var label = LABEL[k] || k.replace(/_add|_pct/, ' ');
    if (PCT[k]) out.push('+' + num(v * 100) + '% ' + label);
    else out.push('+' + num(v) + ' ' + label);
  });
  Object.keys(effects).forEach(function (k) {
    if (k.indexOf('evolve_') === 0) out.unshift('EVOLVES: ' + LABEL[k]);
  });
  return out;
}

/* ---------------------------------------------------------------- draft lab */
safe(function lab() {
  var host = document.getElementById('draftSlots');
  if (!host || !D.cards || !Object.keys(D.cards).length) return;

  var S = { owned: {}, offer: [], rerolls: 2, banishes: 1, banished: {}, luck: 0, event: false, picks: 0 };

  var buildBox = document.getElementById('build');
  var unlockBox = document.getElementById('unlocks');
  var toasts = document.getElementById('toasts');

  function rollRarity() {
    var w = D.rarity.weights.slice(), total = 0, i;
    for (i = 0; i < w.length; i++) { w[i] = w[i] * (1 + S.luck * D.rarity.luck[i]); total += w[i]; }
    var r = Math.random() * total;
    for (i = 0; i < w.length; i++) { r -= w[i]; if (r <= 0) return i; }
    return 0;
  }
  function meets(card) {
    if (card.kind === 'event' && !S.event) return false;
    if ((S.owned[card.id] || 0) >= card.max) return false;
    if (S.banished[card.id]) return false;
    if (card.kind === 'evolution') {
      for (var k in card.requires) { if ((S.owned[k] || 0) < card.requires[k]) return false; }
    }
    return true;
  }
  function pickThree() {
    var pool = Object.keys(D.cards).filter(function (id) { return meets(D.cards[id]); }).map(function (id) { return D.cards[id]; });
    var picked = [];
    for (var n = 0; n < 3 && pool.length; n++) {
      var total = 0;
      pool.forEach(function (c) { total += c.weight; });
      var r = Math.random() * total, idx = 0;
      for (var i = 0; i < pool.length; i++) { r -= pool[i].weight; if (r <= 0) { idx = i; break; } }
      var card = pool.splice(idx, 1)[0];
      var rar = rollRarity();
      if (card.minRarity) rar = Math.max(rar, card.minRarity);
      if (card.kind === 'evolution') rar = 4;
      picked.push({ card: card, rarity: rar });
    }
    return picked;
  }

  function render() {
    host.innerHTML = '';
    S.offer.forEach(function (o, i) {
      var c = o.card, rc = D.rarity.colors[o.rarity];
      var b = el('button', 'card');
      b.type = 'button';
      b.style.setProperty('--rc', c.kind === 'evolution' ? '#ffb86b' : rc);
      b.style.setProperty('--gc', c.color);
      b.dataset.i = i;
      var lines = effectLines(c.effects, D.rarity.power[o.rarity]);
      var req = c.kind === 'evolution'
        ? Object.keys(c.requires).map(function (k) { return D.cards[k].name + ' ×' + c.requires[k]; }).join(' + ')
        : (c.kind === 'event' ? 'Event card' : 'Base card');
      b.innerHTML =
        '<div class="card-top"><span class="card-slot">Card 0' + (i + 1) + '</span><span class="card-rar">' +
          (c.kind === 'evolution' ? 'Evolution' : D.rarity.names[o.rarity]) + '</span></div>' +
        '<div class="card-icon">' + (GLYPH[c.icon] || '✦') + '</div>' +
        '<div class="card-name">' + c.name + '</div>' +
        '<div class="card-eff">' + lines.map(function (l) { return '<span>' + l + '</span>'; }).join('') + '</div>' +
        (c.flavor ? '<div class="card-flavor">' + c.flavor + '</div>' : '') +
        '<div class="card-foot"><span>' + req + '</span><b>Take →</b></div>' +
        ((S.owned[c.id] || 0) ? '<span class="card-stack">×' + S.owned[c.id] + ' owned</span>' : '');
      b.addEventListener('click', function () { take(i, b); });
      host.appendChild(b);
    });
    if (!S.offer.length) host.appendChild(el('p', 'empty', 'Pool exhausted — every card is maxed or banished. Start a new run.'));
  }

  function take(i, node) {
    var o = S.offer[i];
    if (!o) return;
    if (node) node.classList.add('taken');
    S.owned[o.card.id] = (S.owned[o.card.id] || 0) + 1;
    S.picks++;
    checkUnlocks();
    setTimeout(function () { S.offer = pickThree(); render(); sidebar(); }, reduce ? 0 : 190);
    sidebar();
  }

  var seenSyn = {}, seenEvo = {};
  function checkUnlocks() {
    D.synergies.forEach(function (s) {
      if (seenSyn[s.id]) return;
      if (s.parts.every(function (p) { return (S.owned[p] || 0) >= 1; })) {
        seenSyn[s.id] = 1;
        toast('Synergy unlocked', s.name, 'syn');
      }
    });
    Object.keys(D.cards).forEach(function (id) {
      var c = D.cards[id];
      if (c.kind !== 'evolution' || seenEvo[id]) return;
      var ok = Object.keys(c.requires).every(function (k) { return (S.owned[k] || 0) >= c.requires[k]; });
      if (ok) { seenEvo[id] = 1; toast('Evolution available', c.name + ' entered the draft pool', ''); }
    });
  }
  function toast(kind, text, cls) {
    if (!toasts) return;
    var t = el('div', 'toast ' + (cls || ''), '<small>' + kind + '</small>' + text);
    toasts.appendChild(t);
    setTimeout(function () { t.remove(); }, 3600);
  }

  function sidebar() {
    buildBox.innerHTML = '';
    var ids = Object.keys(S.owned);
    document.getElementById('buildCount').textContent = ids.length + (ids.length === 1 ? ' card' : ' cards');
    if (!ids.length) { buildBox.appendChild(el('p', 'empty', 'Take a card to start a run.')); }
    ids.forEach(function (id) {
      var c = D.cards[id];
      var row = el('div', 'bitem');
      row.style.setProperty('--rc', c.color);
      row.innerHTML = '<i>' + (GLYPH[c.icon] || '✦') + '</i><span>' + c.name + '</span><b>×' + S.owned[id] + '</b>';
      buildBox.appendChild(row);
    });

    unlockBox.innerHTML = '';
    var any = false;
    D.synergies.forEach(function (s) {
      if (!s.parts.every(function (p) { return (S.owned[p] || 0) >= 1; })) return;
      any = true;
      var n = el('div', 'ublock syn', '<b>' + s.name + '</b><span>' + s.desc + '</span>');
      unlockBox.appendChild(n);
    });
    Object.keys(D.cards).forEach(function (id) {
      var c = D.cards[id];
      if (c.kind !== 'evolution') return;
      var ok = Object.keys(c.requires).every(function (k) { return (S.owned[k] || 0) >= c.requires[k]; });
      if (!ok) return;
      any = true;
      var req = Object.keys(c.requires).map(function (k) { return D.cards[k].name + ' ×' + c.requires[k]; }).join(' + ');
      unlockBox.appendChild(el('div', 'ublock', '<b>' + c.name + '</b><span>Ready in the draft — needs ' + req + '</span>'));
    });
    if (!any) unlockBox.appendChild(el('p', 'empty', 'Synergies and evolutions appear here as you commit.'));

    var score = 0;
    ids.forEach(function (id) { score += 12; });
    score += Object.keys(seenSyn).length * 22 + Object.keys(seenEvo).length * 30;
    var pct = Math.min(100, Math.round((score / 260) * 100));
    document.getElementById('powerFill').style.width = pct + '%';
    document.getElementById('powerOut').textContent = pct + ' / 100 threat rating';
    document.getElementById('rerollLeft').textContent = S.rerolls;
    document.getElementById('banishLeft').textContent = S.banishes;
    document.getElementById('btnReroll').disabled = S.rerolls <= 0;
    document.getElementById('btnBanish').disabled = S.banishes <= 0 || !S.offer.length;
  }

  document.getElementById('btnReroll').addEventListener('click', function () {
    if (S.rerolls <= 0) return;
    S.rerolls--; S.offer = pickThree(); render(); sidebar();
  });
  document.getElementById('btnBanish').addEventListener('click', function () {
    if (S.banishes <= 0 || !S.offer.length) return;
    var first = S.offer[0];
    S.banished[first.card.id] = 1;
    S.banishes--;
    S.offer.shift();
    render(); sidebar();
    toast('Banished', first.card.name + ' is out of this run', 'syn');
  });
  document.getElementById('btnReset').addEventListener('click', function () {
    S.owned = {}; S.banished = {}; S.rerolls = 2; S.banishes = 1; S.picks = 0;
    seenSyn = {}; seenEvo = {};
    S.offer = pickThree(); render(); sidebar();
  });
  document.getElementById('tglEvent').addEventListener('change', function (e) {
    S.event = e.target.checked;
    S.offer = pickThree(); render(); sidebar();
    toast(e.target.checked ? 'Event pool on' : 'Event pool off',
      e.target.checked ? '12 event cards added, min. Rare' : 'Back to the standard 41-card pool', 'syn');
  });
  var luck = document.getElementById('luck');
  luck.addEventListener('input', function () {
    S.luck = +luck.value;
    document.getElementById('luckOut').textContent = S.luck;
  });
  document.addEventListener('keydown', function (e) {
    var r = host.getBoundingClientRect();
    if (r.bottom < 0 || r.top > window.innerHeight) return;
    var k = e.key.toLowerCase();
    if (k === '1' || k === '2' || k === '3') { var n = document.querySelectorAll('.card')[+k - 1]; if (n) n.click(); }
    else if (k === 'r') document.getElementById('btnReroll').click();
    else if (k === 'b') document.getElementById('btnBanish').click();
  });

  S.offer = pickThree();
  render();
  sidebar();
});

/* ---------------------------------------------------------------- bestiary */
safe(function bestiary() {
  var grid = document.getElementById('mobGrid');
  if (!grid) return;
  var MOBS = [
    { n: 'Walker', w: 1, hp: 20, sp: 60, dm: 8, c: '#7d935f', g: '◍', t: 'melee', d: 'Baseline chaser. Harmless alone, dangerous when it crowds you against a wall.' },
    { n: 'Runner', w: 3, hp: 12, sp: 140, dm: 5, c: '#c76a53', g: '»', t: 'melee', d: 'Arrives in packs of 3–5. Fragile and fast — <b>sidestep the pack</b>, never run straight through it.' },
    { n: 'Tank', w: 6, hp: 120, sp: 40, dm: 15, c: '#66789c', g: '⬢', t: 'melee', d: 'Slow and durable. Walk around it or burn it down; it will never out-position you.' },
    { n: 'Bulwark', w: 6, hp: 95, sp: 44, dm: 14, c: '#7f97ad', g: '⛨', t: 'melee', d: 'Front shield arc. <b>Flank it</b> or break the plate with Sunder Rounds.' },
    { n: 'Spitter', w: 8, hp: 25, sp: 50, dm: 6, c: '#9c62b8', g: '◎', t: 'ranged', d: 'Fires a 10-damage shot every 2.1s from 600 range. Close the gap or strafe off its line.' },
    { n: 'Burrower', w: 9, hp: 38, sp: 118, dm: 10, c: '#a9825f', g: '⌁', t: 'special', d: 'Burrows 1.15s, then erupts for 16 in a 72 radius. <b>The dust ring is the warning.</b>' },
    { n: 'Censer', w: 11, hp: 85, sp: 52, dm: 8, c: '#8ce99a', g: '♨', t: 'special', d: 'Pulses for 7 damage every 1.35s in a 240 radius and explodes for 20 in a 110 radius on death. <b>Kill it at range and stay out of the blast.</b>' },
    { n: 'Stalker', w: 11, hp: 60, sp: 115, dm: 11, c: '#e599f7', g: '➤', t: 'special', d: 'Dashes at 340 speed after a 0.55s telegraph. <b>Watch the dashed line; sidestep when it locks.</b>' },
    { n: 'Exploder', w: 12, hp: 30, sp: 90, dm: 6, c: '#d0a52c', g: '✷', t: 'special', d: 'Detonates on contact for 30 in a 115 radius. Kill it at range, always.' },
    { n: 'Shrieker', w: 13, hp: 34, sp: 72, dm: 0, c: '#b197fc', g: '✹', t: 'ranged', d: 'Support: +35% haste aura in 280 and calls 3 runners every 6s. <b>Kill it first, every time.</b>' },
    { n: 'Golden Zombie', w: 1, hp: 220, sp: 155, dm: 0, c: '#ffd24a', g: '★', t: 'special', d: '0.5% spawn roll. Flees and escapes after 7s. Guaranteed Soul plus <b>+150 Souls</b> in results.' }
  ];
  var max = 220;
  MOBS.forEach(function (m) {
    var a = el('article', 'mob reveal');
    a.style.setProperty('--mc', m.c);
    a.dataset.type = m.t;
    a.innerHTML =
      '<div class="mob-top"><span class="mob-glyph">' + m.g + '</span><h4>' + m.n + '</h4><small>' +
        (m.n === 'Golden Zombie' ? 'any wave' : 'wave ' + m.w) + '</small></div>' +
      '<div class="mob-hp"><i style="--w:' + Math.max(8, Math.round(m.hp / max * 100)) + '%"></i></div>' +
      '<div class="mob-row"><div><b>' + m.hp + '</b>HP</div><div><b>' + m.sp + '</b>speed</div><div><b>' + (m.dm || '—') + '</b>contact</div></div>' +
      '<p>' + m.d + '</p>';
    grid.appendChild(a);
  });
  observeReveals(grid.querySelectorAll('.mob.reveal'));

  document.querySelectorAll('.filter').forEach(function (btn) {
    btn.addEventListener('click', function () {
      document.querySelectorAll('.filter').forEach(function (b) { b.classList.remove('is-on'); b.setAttribute('aria-selected', 'false'); });
      btn.classList.add('is-on'); btn.setAttribute('aria-selected', 'true');
      var f = btn.dataset.filter;
      grid.querySelectorAll('.mob').forEach(function (n) {
        n.classList.toggle('is-hidden', f !== 'all' && n.dataset.type !== f);
      });
    });
  });
});

/* ---------------------------------------------------------------- timeline */
safe(function timeline() {
  var host = document.getElementById('timeline');
  if (!host) return;
  var events = {
    1: ['Walker', 'enemy', 'The first ten kills. Move, and they die on their own.'],
    3: ['Runners', 'enemy', 'Packs of 3–5 fast zombies. Fragile — but they arrive in waves.'],
    5: ['Elites', 'elite', 'Elite chance switches on: 2.5% + 0.4% per wave, capped at 25%. 3× HP, 3× Souls.'],
    6: ['Tank + Bulwark', 'enemy', 'Armour enters the pool. Bulwarks block the front; go around.'],
    8: ['Spitters', 'enemy', 'Ranged pressure begins. Standing still is now a mistake.'],
    9: ['Burrowers', 'enemy', 'They vanish, then erupt. Read the dust ring.'],
    10: ['Alpha Brute + Gate', 'boss', 'First boss: 1500 HP slams. After it, the Gate offers three routes and a Contract.'],
    11: ['Censer + Stalkers', 'enemy', 'Censers pulse 7 damage in 240 and explode on death; Stalkers telegraph a 340-speed dash.'],
    12: ['Exploders', 'enemy', 'Contact detonation, 30 damage in 115. Kill them early.'],
    13: ['Shriekers', 'enemy', 'Haste aura plus runner calls. Priority target every single time.'],
    14: ['Hive elites', 'elite', 'Elites can split into runners on death.'],
    16: ['Plated elites', 'elite', 'Front shield plates appear on elites. Sunder or flank.'],
    20: ['Siege Warden + Gate', 'boss', 'Ember lanes. HP scaling jumps from +12% to +19% per wave right after this.'],
    21: ['Frenzied elites', 'elite', 'Below half health, elites gain +45% speed and +30% damage.'],
    30: ['The Bellkeeper + Gate', 'boss', 'Toll rings and censer summons. Spawn queue is now 4 zombies per tick.'],
    40: ['The Hollow Sun — Act IV clear', 'win', 'Beat this and the run is won. You can bank or roll straight into Endless.']
  };
  var maxQuota = 10 + 5 * 39;
  [1, 11, 21, 31].forEach(function (s, i) {
    var lbl = el('span', 'tl-act', 'ACT ' + ['I', 'II', 'III', 'IV'][i]);
    lbl.style.left = ((s - 1) * 28 + 14) + 'px';
    host.appendChild(lbl);
  });
  for (var w = 1; w <= 40; w++) {
    var quota = 10 + 5 * (w - 1);
    var col = el('div', 'tl-col' + (events[w] ? ' tl-' + events[w][1] : ''));
    col.tabIndex = 0;
    var bar = el('i', 'tl-bar');
    bar.style.height = Math.round((quota / maxQuota) * 122 + 10) + 'px';
    col.appendChild(bar);
    col.appendChild(el('span', 'tl-num', w % 5 === 0 || w === 1 ? String(w) : ''));
    var ev = events[w];
    if (ev) {
      col.appendChild(el('span', 'tl-mark', ev[1] === 'boss' ? '☠' : ev[1] === 'win' ? '⚑' : ev[1] === 'elite' ? '◆' : '●'));
      var tip = el('div', 'tl-tip');
      tip.innerHTML = '<b>Wave ' + w + ' · ' + ev[0] + '</b><span>' + ev[2] + '</span>';
      col.appendChild(tip);
    }
    host.appendChild(col);
  }
});

/* ---------------------------------------------------------------- seasonal cards + countdown */
safe(function fest() {
  var boxes = { festCards: 'xmas_', moonCards: 'moon_' };
  Object.keys(boxes).forEach(function (boxId) {
    var box = document.getElementById(boxId);
    if (!box || !D.cards) return;
    Object.keys(D.cards).forEach(function (id) {
      var c = D.cards[id];
      if (c.kind !== 'event' || id.indexOf(boxes[boxId]) !== 0) return;
      var s = el('span', c.minRarity === 3 ? 'epic' : '');
      s.textContent = c.name + (c.minRarity === 3 ? ' · Epic+' : ' · Rare+');
      box.appendChild(s);
    });
  });
  var state = document.getElementById('festState');
  var days = document.getElementById('festDays');
  if (!state) return;
  function windowFor(now, name, startMonth, startDay, endMonth, endDay) {
    var y = now.getFullYear();
    var start, end;
    if (endMonth < startMonth) {
      start = new Date(y - 1, startMonth, startDay);
      end = new Date(y, endMonth, endDay + 1);
      if (now >= end) { start = new Date(y, startMonth, startDay); end = new Date(y + 1, endMonth, endDay + 1); }
    } else {
      start = new Date(y, startMonth, startDay);
      end = new Date(y, endMonth, endDay + 1);
      if (now >= end) { start = new Date(y + 1, startMonth, startDay); end = new Date(y + 1, endMonth, endDay + 1); }
    }
    return { name: name, start: start, end: end };
  }
  function check() {
    var now = new Date();
    var seasons = [
      windowFor(now, 'Blood Moon', 9, 1, 9, 31),
      windowFor(now, 'Winterfest', 11, 1, 0, 6)
    ];
    var live = null;
    var next = null;
    seasons.forEach(function (s) {
      if (now >= s.start && now < s.end) live = s;
      else if (!next || s.start < next.start) next = s;
    });
    if (live) {
      var left = Math.ceil((live.end - now) / 86400000);
      state.textContent = live.name + ' is live';
      days.textContent = ' · ' + left + ' day' + (left === 1 ? '' : 's') + ' left';
    } else if (next) {
      var away = Math.ceil((next.start - now) / 86400000);
      state.textContent = 'Off season';
      days.textContent = ' · ' + next.name + ' returns in ~' + away + ' days';
    }
  }
  check();
  setInterval(check, 60000);
});

/* ---------------------------------------------------------------- lightbox */
safe(function lightbox() {
  var lb = document.getElementById('lightbox'), img = document.getElementById('lightboxImg'), close = document.getElementById('lbClose');
  if (!lb) return;
  document.querySelectorAll('.cell').forEach(function (cell) {
    cell.addEventListener('click', function () {
      img.src = cell.dataset.full;
      img.alt = (cell.querySelector('img') || {}).alt || '';
      lb.hidden = false;
      document.body.style.overflow = 'hidden';
    });
  });
  function shut() { lb.hidden = true; document.body.style.overflow = ''; }
  close.addEventListener('click', shut);
  lb.addEventListener('click', function (e) { if (e.target === lb) shut(); });
  document.addEventListener('keydown', function (e) { if (e.key === 'Escape' && !lb.hidden) shut(); });
});

})();
