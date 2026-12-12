import importlib.util,unittest,tempfile,json,subprocess,os,zipfile,hashlib,datetime
from pathlib import Path
from unittest.mock import patch
ROOT=Path(__file__).resolve().parent
class Delivery(unittest.TestCase):
 def module(self,name):
  spec=importlib.util.spec_from_file_location('task',ROOT/name);m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m);return m
 def case(self,name,action='--launch',wrong_account=False,running=False,wrong_prefix=False,incomplete=False,corrupt_metadata=False,expired=False):
  m=self.module(name);calls=[];deadline=None;script=None
  def gc(args,timeout=180):
   nonlocal deadline,script
   calls.append(args)
   if args[:3]==['compute','instances','describe']:
    meta={'epic-prefix':('wrong' if wrong_prefix else m.PREVIOUS)};sch={}
    if script is not None:
     meta={'epic-prefix':m.PREFIX,'epic-deadline':deadline,'startup-script':script+('oops' if corrupt_metadata else '')}
     sch={'terminationTime':deadline,'instanceTerminationAction':'STOP','automaticRestart':True}
    return json.dumps({'status':'RUNNING' if running else 'TERMINATED','machineType':'x/n2-custom-6-131072-ext','metadata':{'items':[{'key':k,'value':v} for k,v in meta.items()]},'scheduling':sch})
   if args[:2]==['storage','cat']:
    return json.dumps({'completado':not incomplete,'jobs':[{'completado':not incomplete}],'exit':{'exit_code':0}})
   if args[:3]==['compute','instances','set-scheduling']:deadline=next(x.split('=',1)[1] for x in args if x.startswith('--termination-time='))
   if args[:3]==['compute','instances','add-metadata']:script=Path(next(x.split('startup-script=',1)[1] for x in args if x.startswith('--metadata-from-file='))).read_text()
   return ''
  orig=subprocess.run
  def run(args,**kw):
   if args[:3]==['gcloud','config','get-value']:return subprocess.CompletedProcess(args,0,('wrong' if wrong_account else m.ACCOUNT)+'\n','')
   return orig(args,**kw)
  class Clock(datetime.datetime):
   @classmethod
   def now(cls,tz=None):return cls(2026,12,9,12,tzinfo=datetime.timezone.utc) if expired else cls(2026,12,8,13,tzinfo=datetime.timezone.utc)
  error=None
  with tempfile.TemporaryDirectory() as td,patch.object(m,'gc',gc),patch.object(m.Path,'home',return_value=Path(td)),patch.object(m.subprocess,'run',run),patch.object(m.datetime,'datetime',Clock),patch('sys.argv',[name]+([action] if action else [])):
   try:
    m.main()
   except RuntimeError as e:error=e
  return calls,error
 def test_good_launch_both(self):
  for name in ['epic_auc_mayo.py','epic_auc_mayo.py']:
   calls,e=self.case(name);self.assertIsNone(e);self.assertEqual(sum(a[:3]==['compute','instances','start'] for a in calls),1)
 def test_read_only(self):
  for action in ['--status',None]:
   calls,e=self.case('epic_auc_mayo.py',action);self.assertIsNone(e)
   self.assertFalse(any(a[:2]==['storage','cp'] or a[2:3] in [['start'],['set-scheduling'],['add-metadata']] for a in calls))
 def test_reject_before_mutation(self):
  for kw in ['wrong_account','running','wrong_prefix','incomplete']:
   calls,e=self.case('epic_auc_mayo.py',**{kw:True});self.assertIsNotNone(e)
   self.assertFalse(any(a[:2]==['storage','cp'] or a[2:3]==['start'] for a in calls))
 def test_corrupt_metadata_never_starts(self):
  calls,e=self.case('epic_auc_mayo.py',corrupt_metadata=True);self.assertIsNotNone(e);self.assertFalse(any(a[2:3]==['start'] for a in calls))
 def test_expired_never_mutates(self):
  calls,e=self.case('epic_auc_mayo.py',expired=True);self.assertIsNotNone(e)
  self.assertFalse(any(a[:2]==['storage','cp'] or a[2:3]==['start'] for a in calls))
 def test_scope_and_payload(self):
  for name in ['epic_auc_mayo.py','epic_auc_mayo.py']:
   m=self.module(name);f=m.package();self.assertTrue(f)
   for n,c in f.items():
    if n.endswith('.sh'):subprocess.run(['bash','-n'],input=c,text=True,check=True)
  f=self.module('epic_auc_mayo.py').package()
  self.assertIn('metrica: "auc"',f['config-epic.yaml'])
  self.assertIn('auc_binary(tb_pred$clase01',f['run.R'])
  self.assertIn('set(t,j="prob",value=prob)',f['protocol.R'])
  self.assertNotIn("source('/home/ds/epic_auc_mayo_v1/paquete/fixed.R')",f['run.R'])
  self.assertIn('202103',f['protocol.R'])
 def test_snapshots(self):
  for folder in ['epic_auc_mayo_v1']:
   with tempfile.TemporaryDirectory() as td:
    r=Path(td);(r/'resultados').mkdir();(r/'resultados/auc_mayo_230047').mkdir();(r/'resultados/auc_mayo_230047/COMPLETADO.txt').write_text('ok');(r/'worker.log').write_text('test')
    subprocess.run(['python3',str(ROOT/folder/'snapshot.py')],check=True,env=dict(os.environ,WALK_ROOT=td))
    self.assertTrue(json.loads((r/'progress.json').read_text())['completado'])
    with zipfile.ZipFile(r/'snapshot.zip') as z:
     for n,h in json.loads(z.read('SHA256.json')).items():self.assertEqual(hashlib.sha256(z.read(n)).hexdigest(),h)
if __name__=='__main__':unittest.main()
