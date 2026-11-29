import fs from 'node:fs';
import path from 'node:path';

const eventFile=path.join(process.argv[2],'completion-event.json');
let lastEnd=0;
const poll=()=>{
  try {
    const event=JSON.parse(fs.readFileSync(eventFile,'utf8'));
    if(event.endedAt<=lastEnd || Date.now()-event.endedAt>30000) return;
    lastEnd=event.endedAt;
    process.stdout.write(JSON.stringify(event)+'\n');
  } catch {}
};
const timer=setInterval(poll,1000);
process.stdin.resume();
process.stdin.on('end',()=>clearInterval(timer));
poll();
