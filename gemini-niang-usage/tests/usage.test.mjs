import test from 'node:test';
import assert from 'node:assert/strict';
import {parseUsage,readUsage} from '../runtime/usage.mjs';

const report={status:'SUCCESS',command:{name:'usage',data:{groups:[
  {buckets:[{id:'3p-weekly',remaining_fraction:0.455},{id:'3p-5h',remaining_fraction:1}]},
  {buckets:[{id:'gemini-weekly',remaining_fraction:0.71,reset_time:'2026-11-30T12:30:00Z'},
    {id:'gemini-5h',remaining_fraction:0},{id:'gemini-argon-weekly',remaining_fraction:1}]}
]}}};
test('four Antigravity windows are identified by bucket ID',()=>{
  const usage=parseUsage(JSON.stringify(report));
  assert.deepEqual(usage.windows.map(w=>[w.group,w.minutes,w.remaining]),[
    ['gemini',300,0],['gemini',10080,71],['third-party',300,100],['third-party',10080,45.5]
  ]);
  assert.equal(usage.windows[1].resetsAt,Date.parse('2026-11-30T12:30:00Z')/1000);
  assert.equal(usage.windows[3].resetsAt,null);
});
test('missing and malformed quota does not become zero',()=>{
  const fixture=structuredClone(report);
  fixture.command.data.groups[0].buckets[0].remaining_fraction=null;
  fixture.command.data.groups[0].buckets[1].remaining_fraction=1.1;
  assert.equal(parseUsage(JSON.stringify(fixture)).windows.length,2);
  assert.throws(()=>parseUsage(JSON.stringify({status:'SUCCESS'})));
});
test('CLI uses the quota-only command and rejects failures',async()=>{
  const run=(file,args,options,done)=>{
    assert.equal(file,'fixture-agy');
    assert.deepEqual(args,['-p','/usage','--output-format','json']);
    assert.equal(options.windowsHide,true);
    done(null,JSON.stringify(report));
    return {};
  };
  assert.equal((await readUsage('fixture-agy',{run})).windows.length,4);
  const failing=(_file,_args,_options,done)=>{done({code:'ENOENT'});return {};};
  const result=await readUsage('fixture-agy',{run:failing});
  assert.equal(result.errorCode,'cli-missing');
  assert.equal(result.clearPrevious,true);
  assert.deepEqual(result.windows,[]);
});
