// Liest Programmtext von der Eingabe und gibt aus: Kommentare, oberste Namen und alle Namen, die benutzt, aber hier nicht erklärt werden
// Nur für pruefen.mjs. node --expose-internals namen.cjs < datei.js
const acorn = require('internal/deps/acorn/acorn/dist/acorn');
const code = require('node:fs').readFileSync(0, 'utf8');
const kommentare = [];
const baum = acorn.parse(code, { ecmaVersion: 'latest', sourceType: 'script', allowAwaitOutsideFunction: true, onComment: (block, text, a, b) => kommentare.push([a, b]) });
const frei = [];

// Alle Namen, die ein Muster einführt: { a, b: [c], ...d } = …
function ausMuster(m, l = []) {
  if (!m) return l;
  if (m.type === 'Identifier') l.push(m.name);
  if (m.type === 'ObjectPattern') m.properties.forEach(p => ausMuster(p.type === 'RestElement' ? p.argument : p.value, l));
  if (m.type === 'ArrayPattern') m.elements.forEach(p => ausMuster(p, l));
  if (m.type === 'RestElement') ausMuster(m.argument, l);
  if (m.type === 'AssignmentPattern') ausMuster(m.left, l);
  return l;
}
// Was in einem Block selbst angelegt wird
function erklaert(anweisungen) {
  const l = new Set();
  for (const a of anweisungen) {
    if (a.type === 'VariableDeclaration') a.declarations.forEach(d => ausMuster(d.id).forEach(n => l.add(n)));
    if (a.type === 'FunctionDeclaration' || a.type === 'ClassDeclaration') l.add(a.id.name);
  }
  return l;
}
const kennt = (name, ebenen) => ebenen.some(e => e.has(name));

function geh(k, ebenen) {
  if (!k || typeof k.type !== 'string') return;
  switch (k.type) {
    case 'Identifier':
      if (!kennt(k.name, ebenen) && k.name !== 'arguments') frei.push([k.name, k.start]);
      return;
    case 'MemberExpression':
      geh(k.object, ebenen);
      if (k.computed) geh(k.property, ebenen);
      return;
    case 'Property':
    case 'PropertyDefinition':
    case 'MethodDefinition':
      if (k.computed) geh(k.key, ebenen);
      geh(k.value, ebenen);
      return;
    case 'FunctionDeclaration':
    case 'FunctionExpression':
    case 'ArrowFunctionExpression': {
      const innen = [new Set(k.params.flatMap(p => ausMuster(p))), ...ebenen];
      if (k.type === 'FunctionExpression' && k.id) innen[0].add(k.id.name);
      k.params.forEach(p => geh(p, innen));
      geh(k.body, innen);
      return;
    }
    case 'BlockStatement':
    case 'Program':
    case 'StaticBlock': {
      const innen = [erklaert(k.body), ...ebenen];
      k.body.forEach(x => geh(x, innen));
      return;
    }
    case 'SwitchStatement': {
      geh(k.discriminant, ebenen);
      const innen = [erklaert(k.cases.flatMap(c => c.consequent)), ...ebenen];
      k.cases.forEach(c => { geh(c.test, innen); c.consequent.forEach(x => geh(x, innen)); });
      return;
    }
    case 'ForStatement':
    case 'ForOfStatement':
    case 'ForInStatement': {
      const kopf = k.type === 'ForStatement' ? k.init : k.left;
      const innen = [erklaert(kopf ? [kopf] : []), ...ebenen];
      ['init', 'left', 'right', 'test', 'update', 'body'].forEach(t => geh(k[t], innen));
      return;
    }
    case 'CatchClause':
      geh(k.body, [new Set(ausMuster(k.param)), ...ebenen]);
      return;
    case 'LabeledStatement':
      geh(k.body, ebenen);
      return;
    case 'BreakStatement':
    case 'ContinueStatement':
      return;
  }
  for (const [name, wert] of Object.entries(k)) {
    if (name === 'type' || name === 'start' || name === 'end') continue;
    if (Array.isArray(wert)) wert.forEach(x => geh(x, ebenen));
    else if (wert && typeof wert === 'object') geh(wert, ebenen);
  }
}
geh(baum, []);
const erste = new Map();
frei.forEach(([n, s]) => { if (!erste.has(n)) erste.set(n, s); });
console.log(JSON.stringify({ kommentare, oben: [...erklaert(baum.body)], frei: [...erste] }));
