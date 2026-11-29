import fs from 'node:fs';
import path from 'node:path';
import {fileURLToPath} from 'node:url';
import {readUsage,resolveAgyExecutable} from './usage.mjs';

const root=path.resolve(path.dirname(fileURLToPath(import.meta.url)),'..');
let config={};
try{config=JSON.parse(fs.readFileSync(path.join(root,'installation.json'),'utf8').replace(/^\uFEFF/,''));}catch{}
const result=await readUsage(resolveAgyExecutable(config.agyPath));
// Deliberately omit account identities, fingerprints, credentials and raw replies.
const report={quotaAvailable:result.ok,queryOk:result.queryOk,windows:result.windows,error:result.error??null};
if(process.argv.includes('--json'))console.log(JSON.stringify(report,null,2));
else {
  for(const window of report.windows)console.log(window.groupLabel+' · '+window.label+'：剩余 '+window.remaining+'%');
  if(report.error)console.log(report.error);
}
process.exitCode=report.queryOk?0:1;
