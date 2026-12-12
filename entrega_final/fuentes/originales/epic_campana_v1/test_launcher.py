import importlib.util,tempfile,json,unittest
from pathlib import Path
from unittest.mock import patch
src=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('launcher',src/'launch.py');m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
class T(unittest.TestCase):
 def setUp(self):
  self.tmp=tempfile.TemporaryDirectory();self.home=Path(self.tmp.name);m.HERE=self.home;m.STATE=self.home/'campana.json'
  (self.home/'SHA256SUMS').write_text('');(self.home/'startup.sh').write_text('test');self.calls=[]
 def tearDown(self):self.tmp.cleanup()
 def gc(self,args,timeout=120):
  self.calls.append(args)
  if args[:2]==['billing','projects']:return json.dumps({'billingEnabled':True})
  if args[:2]==['compute','project-info']:return json.dumps({'quotas':[{'metric':'CPUS_ALL_REGIONS','limit':12,'usage':0}]})
  if args[:2]==['compute','regions']:return json.dumps({'quotas':[{'metric':'DISKS_TOTAL_GB','limit':2048,'usage':1536}]})
  if args[:3]==['compute','instances','list']:return json.dumps([{'name':'exp-rapida-100267','status':'TERMINATED','serviceAccounts':[{'email':'test@example.com'}]}])
  if args[:2]==['compute','images']:return json.dumps({'status':'READY'})
  return ''
 def test_two_arms_deadline(self):
  with patch.object(m,'gc',self.gc),patch.object(m.subprocess,'Popen'),patch.object(m.Path,'home',return_value=self.home):m.main()
  jobs=[x for x in self.calls if x[:3]==['compute','instances','create']]
  self.assertEqual(len(jobs),2)
  s=json.loads(m.STATE.read_text())
  for j in jobs:
   for flag in ['--machine-type=n2-custom-6-131072-ext','--termination-time='+s['deadline_utc'],'--instance-termination-action=STOP','--restart-on-failure']:self.assertIn(flag,j)
  self.assertEqual({j['arm'] for j in s['jobs']},{'control','sin3'})
 def test_duplicate(self):
  m.STATE.write_text('{}')
  with patch.object(m,'gc') as gc,self.assertRaises(RuntimeError):m.main()
  gc.assert_not_called()
 def test_insufficient_disk(self):
  def low(args,timeout=120):
   if args[:2]==['compute','regions']:return json.dumps({'quotas':[{'metric':'DISKS_TOTAL_GB','limit':2048,'usage':1800}]})
   return self.gc(args,timeout)
  with patch.object(m,'gc',low),self.assertRaises(RuntimeError):m.main()
  self.assertFalse(any(x[:3]==['compute','instances','create'] for x in self.calls))
unittest.main()
