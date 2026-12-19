#!/usr/bin/env node
// Regenerates site/data.js from the Godot data sources.
//
//   node tools/gen-site-data.js          write site/data.js
//   node tools/gen-site-data.js --check  diff against the existing site/data.js
//
// Sources:
//   data/upgrade_database.gd  -> UPGRADES (the card pool)
//   data/balance.gd           -> GAME_VERSION, RARITY_*, SYNERGIES
//
// The emitted JSON keeps the source number literals (0.30 -> 0.3, 2.0 -> 2.0,
// 60.0 in weights -> 60) and the exact key order the draft lab expects:
//   cards:    id,name,icon,color,weight,max,effects,flavor[,desc],kind[,requires|minRarity]
//   synergy:  id,name(title case),parts,desc
//   rarity:   names,colors,power,weights,luck

'use strict';

const fs = require('fs');
const path = require('path');

const ROOT = path.join(__dirname, '..');

// --- minimal GDScript literal parser --------------------------------------

class Num {
	constructor(raw) { this.raw = raw; }
}

function makeParser(src) {
	let i = 0;

	function skipWs() {
		for (;;) {
			while (i < src.length && /\s/.test(src[i])) i++;
			if (src[i] === '#') {
				while (i < src.length && src[i] !== '\n') i++;
				continue;
			}
			break;
		}
	}

	function parseString() {
		const q = src[i++];
		let out = '';
		while (i < src.length && src[i] !== q) {
			if (src[i] === '\\') {
				i++;
				const c = src[i++];
				out += ({ n: '\n', t: '\t', r: '\r' })[c] !== undefined ? ({ n: '\n', t: '\t', r: '\r' })[c] : c;
			} else {
				out += src[i++];
			}
		}
		i++; // closing quote
		return out;
	}

	function parseNumber() {
		const m = /^[-+]?\d+(\.\d+)?([eE][-+]?\d+)?/.exec(src.slice(i));
		if (!m) throw new Error('expected number at offset ' + i + ': ' + JSON.stringify(src.slice(i, i + 24)));
		i += m[0].length;
		return new Num(m[0]);
	}

	function parseValue() {
		skipWs();
		const c = src[i];
		if (c === '{') return parseObject();
		if (c === '[') return parseArray();
		if (c === '"' || c === "'") return parseString();
		if (src.startsWith('true', i)) { i += 4; return true; }
		if (src.startsWith('false', i)) { i += 5; return false; }
		return parseNumber();
	}

	function parseObject() {
		i++; // {
		const obj = {};
		for (;;) {
			skipWs();
			if (src[i] === '}') { i++; return obj; }
			const key = parseString();
			skipWs();
			if (src[i] !== ':') throw new Error('expected : at offset ' + i);
			i++;
			obj[key] = parseValue();
			skipWs();
			if (src[i] === ',') { i++; continue; }
			if (src[i] === '}') { i++; return obj; }
			throw new Error('expected , or } at offset ' + i);
		}
	}

	function parseArray() {
		i++; // [
		const arr = [];
		for (;;) {
			skipWs();
			if (src[i] === ']') { i++; return arr; }
			arr.push(parseValue());
			skipWs();
			if (src[i] === ',') { i++; continue; }
			if (src[i] === ']') { i++; return arr; }
			throw new Error('expected , or ] at offset ' + i);
		}
	}

	return {
		// Parse the first literal value at or after `from`.
		value(from) {
			i = from;
			return parseValue();
		},
		// Offset of the first literal character at or after `from`.
		firstLiteral(from) {
			i = from;
			skipWs();
			return i;
		},
	};
}

// --- JSON emitter that keeps raw number tokens -----------------------------

function emit(v) {
	if (v instanceof Num) return v.raw;
	if (typeof v === 'string') return JSON.stringify(v);
	if (typeof v === 'boolean') return v ? 'true' : 'false';
	if (typeof v === 'number') return String(v);
	if (Array.isArray(v)) return '[' + v.map(emit).join(',') + ']';
	return '{' + Object.keys(v).map((k) => JSON.stringify(k) + ':' + emit(v[k])).join(',') + '}';
}

// Keep source float literals honest: strip trailing zeros but keep one
// decimal ("0.30" -> "0.3", "2.0" -> "2.0"). Integer literals pass through.
function smartNum(n) {
	if (!(n instanceof Num)) throw new Error('expected a number literal');
	const raw = n.raw;
	if (!raw.includes('.')) return raw;
	let s = raw.replace(/0+$/, '');
	if (s.endsWith('.')) s += '0';
	return s;
}

function intNum(n) {
	return String(parseInt(n.raw, 10));
}

function titleCase(s) {
	return s.toLowerCase().replace(/\b\w/g, (c) => c.toUpperCase());
}

// --- collect the sources ----------------------------------------------------

// Absolute offset (in `src`) of the first `openChar` at or after `constName`.
function literalOffset(src, constName, openChar) {
	const m = new RegExp('const\\s+' + constName + '\\s*:?=?\\s*').exec(src);
	if (!m) throw new Error(constName + ' not found in source');
	const idx = src.indexOf(openChar, m.index + m[0].length);
	if (idx < 0) throw new Error(constName + ': no ' + openChar + ' after declaration');
	return idx;
}

const upgradesSrc = fs.readFileSync(path.join(ROOT, 'data', 'upgrade_database.gd'), 'utf8');
const balanceSrc = fs.readFileSync(path.join(ROOT, 'data', 'balance.gd'), 'utf8');
const parser = makeParser(upgradesSrc);
const balanceParser = makeParser(balanceSrc);

const UPGRADES = parser.value(literalOffset(upgradesSrc, 'UPGRADES', '{'));

const version = /const\s+GAME_VERSION\s*:?=\s*"([^"]+)"/.exec(balanceSrc)[1];

function balanceArray(name) {
	return balanceParser.value(literalOffset(balanceSrc, name, '['));
}

const SYNERGIES_SRC = balanceArray('SYNERGIES');

// --- build the payload -------------------------------------------------------

const cards = {};
for (const id of Object.keys(UPGRADES)) {
	const def = UPGRADES[id];
	const kind = def.evolution === true ? 'evolution' : (def.event ? 'event' : 'base');
	const card = {
		id: id,
		name: def.name !== undefined ? def.name : id,
		icon: def.icon !== undefined ? def.icon : 'damage',
		color: def.color !== undefined ? def.color : '#ffffff',
		weight: def.weight !== undefined ? def.weight : new Num('10'),
		max: def.max_stacks !== undefined ? def.max_stacks : new Num('1'),
		effects: def.effects !== undefined ? def.effects : {},
		flavor: def.flavor !== undefined ? def.flavor : '',
	};
	if (kind === 'event' && def.desc !== undefined) card.desc = def.desc;
	card.kind = kind;
	if (kind === 'evolution') card.requires = def.requires;
	if (kind === 'event' && def.min_rarity !== undefined) card.minRarity = def.min_rarity;
	cards[id] = card;
}

const synergies = SYNERGIES_SRC.map((s) => ({
	id: s.id,
	name: titleCase(s.name),
	parts: s.upgrades,
	desc: s.desc,
}));

const rarity = {
	names: balanceArray('RARITY_NAMES'),
	colors: balanceArray('RARITY_COLORS'),
	power: balanceArray('RARITY_POWER').map((n) => new Num(smartNum(n))),
	weights: balanceArray('RARITY_BASE_WEIGHTS').map((n) => new Num(intNum(n))),
	luck: balanceArray('RARITY_LUCK_SHIFT').map((n) => new Num(smartNum(n))),
};

// raw-token pass for card numbers (effects, weight, max, minRarity, requires)
function rawify(v) {
	if (v instanceof Num) return new Num(smartNum(v));
	if (Array.isArray(v)) return v.map(rawify);
	if (v && typeof v === 'object') {
		const out = {};
		for (const k of Object.keys(v)) out[k] = rawify(v[k]);
		return out;
	}
	return v;
}
for (const id of Object.keys(cards)) {
	const c = cards[id];
	c.weight = rawify(c.weight);
	c.max = rawify(c.max);
	c.effects = rawify(c.effects);
	if (c.requires) c.requires = rawify(c.requires);
	if (c.minRarity) c.minRarity = rawify(c.minRarity);
}

const payload = { cards: cards, synergies: synergies, rarity: rarity };

const header = '/* Generated from data/upgrade_database.gd + data/balance.gd (v' + version + '). Do not hand-edit. */';
const body = 'window.RNG_DATA = ' + emit(payload) + ';';
const output = header + '\n' + body + '\n';

// --- write or check ----------------------------------------------------------

const target = path.join(ROOT, 'site', 'data.js');

if (process.argv.includes('--check')) {
	if (!fs.existsSync(target)) {
		console.error('no existing ' + target + ' to compare against');
		process.exit(1);
	}
	const current = fs.readFileSync(target, 'utf8');
	const curLines = current.split(/\r?\n/);
	const newLines = output.split('\n');
	if (curLines[1] === newLines[1] ) {
		console.log('IDENTICAL payload (line 2). Current header: ' + JSON.stringify(curLines[0]));
		console.log('New header would be:      ' + JSON.stringify(newLines[0]));
	} else {
		// first difference
		const a = curLines[1];
		const b = newLines[1];
		let k = 0;
		while (k < Math.min(a.length, b.length) && a[k] === b[k]) k++;
		console.log('DIFFERS at column ' + k);
		console.log('current: ...' + JSON.stringify(a.slice(Math.max(0, k - 60), k + 60)));
		console.log('new:     ...' + JSON.stringify(b.slice(Math.max(0, k - 60), k + 60)));
		process.exit(2);
	}
} else {
	fs.writeFileSync(target, output, 'utf8');
	console.log('wrote ' + path.relative(ROOT, target) + ' (' + output.length + ' bytes, v' + version + ')');
}