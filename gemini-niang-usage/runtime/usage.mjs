import fs from 'node:fs';
import path from 'node:path';
import {execFile} from 'node:child_process';
import {randomUUID} from 'node:crypto';

export const quotaWindows = new Map([
  ['gemini-5h', {group:'gemini', groupLabel:'Gemini Models', minutes:300, label:'5 小时'}],
  ['gemini-weekly', {group:'gemini', groupLabel:'Gemini Models', minutes:10080, label:'1 周'}],
  ['3p-5h', {group:'third-party', groupLabel:'Claude and GPT models', minutes:300, label:'5 小时'}],
  ['3p-weekly', {group:'third-party', groupLabel:'Claude and GPT models', minutes:10080, label:'1 周'}],
]);

export function parseUsage(json, observedAt=Date.now()) {
  const report=JSON.parse(json.replace(/^\uFEFF/,''));
  if(report?.status!=='SUCCESS' || report.command?.name!=='usage' || !Array.isArray(report.command.data?.groups)) {
    throw new Error('Invalid agy usage report');
  }
  const buckets=new Map();
  for(const group of report.command.data.groups) {
    if(!Array.isArray(group?.buckets))continue;
    for(const bucket of group.buckets) {
      const fraction=bucket?.remaining_fraction;
      if(!quotaWindows.has(bucket?.id) || !Number.isFinite(fraction) || fraction<0 || fraction>1)continue;
      if(buckets.has(bucket.id))throw new Error('Ambiguous agy quota');
      const reset=typeof bucket.reset_time==='string'?Date.parse(bucket.reset_time):NaN;
      buckets.set(bucket.id,{id:bucket.id,...quotaWindows.get(bucket.id),remaining:Math.round(fraction*1000)/10,
        used:Math.round((1-fraction)*1000)/10,resetsAt:Number.isFinite(reset)?Math.floor(reset/1000):null});
    }
  }
  return {ok:true,queryOk:true,observedAt,windows:[...quotaWindows.keys()].flatMap(id=>buckets.has(id)?[buckets.get(id)]:[])};
}

export function resolveAgyExecutable(configuredPath) {
  if(configuredPath)return configuredPath;
  const local=process.env.LOCALAPPDATA;
  if(local){const candidate=path.join(local,'agy','bin','agy.exe');if(fs.existsSync(candidate))return candidate;}
  return process.platform==='win32'?'agy.exe':'agy';
}

export function readUsage(cli=resolveAgyExecutable(), {timeoutMs=90000,run=execFile}={}) {
  return new Promise(resolve=>{
    const fail=(errorCode,error)=>resolve({ok:false,queryOk:false,clearPrevious:true,windows:[],errorCode,error});
    run(cli,['-p','/usage','--output-format','json'],{timeout:timeoutMs,windowsHide:true,maxBuffer:1024*1024},(error,stdout)=>{
      if(error?.code==='ENOENT'){fail('cli-missing','找不到 agy.exe，请安装 Antigravity CLI。');return;}
      if(error){fail('cli-error','查询失败，请检查 agy 登录和网络。');return;}
      try{resolve(parseUsage(stdout));}catch{fail('invalid-report','无法读取额度，请确认 agy 已登录并更新至新版。');}
    }).stdin?.end();
  });
}

export function atomicJson(file,data) {
  fs.mkdirSync(path.dirname(file),{recursive:true});
  const tmp=file+'.'+process.pid+'.'+randomUUID()+'.tmp';
  try{fs.writeFileSync(tmp,JSON.stringify(data,null,2)+'\n');fs.renameSync(tmp,file);}
  finally{try{fs.unlinkSync(tmp);}catch{}}
}

export function freshness(window,observedAt,now=Date.now()) {
  if(!window || !Number.isFinite(observedAt))return 'unavailable';
  if(Number.isFinite(window.resetsAt) && window.resetsAt>0 && window.resetsAt*1000<=now)return 'expired';
  return now-observedAt>300000?'stale':'fresh';
}
