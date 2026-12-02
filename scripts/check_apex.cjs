const fs = require('node:fs');
const path = require('node:path');
const { ApexParserFactory, ApexErrorListener } = require('@apexdevtools/apex-parser');
const root = path.resolve(__dirname, '..');
let count = 0;
const errors = [];
class Listener extends ApexErrorListener {
  constructor(file) { super(); this.file = file; }
  apexSyntaxError(line, column, message) { errors.push(`${this.file}:${line}:${column}: ${message}`); }
}
function visit(dir) {
  for (const entry of fs.readdirSync(dir, { withFileTypes: true })) {
    const file = path.join(dir, entry.name);
    if (entry.isDirectory()) { visit(file); continue; }
    const ext = path.extname(file);
    if (!['.cls', '.trigger', '.apex'].includes(ext)) continue;
    const listener = new Listener(path.relative(root, file));
    const { parser } = ApexParserFactory.createLexerAndParser(fs.readFileSync(file, 'utf8'), listener);
    if (ext === '.cls') parser.compilationUnit();
    else if (ext === '.trigger') parser.triggerUnit();
    else parser.anonymousUnit();
    count++;
  }
}
visit(path.join(root, 'force-app')); visit(path.join(root, 'scripts', 'apex'));
if (errors.length) { console.error(errors.join('\n')); process.exitCode = 1; }
else console.log(`Sintaxis Apex: ${count} archivos, 0 errores. No compila ni ejecuta en Salesforce.`);
