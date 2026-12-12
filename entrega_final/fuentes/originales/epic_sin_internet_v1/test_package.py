import unittest,importlib.util,json,tempfile
from pathlib import Path
from unittest.mock import patch
import yaml
ROOT=Path(__file__).resolve().parent
spec=importlib.util.spec_from_file_location('launcher',ROOT/'launch.py');m=importlib.util.module_from_spec(spec);spec.loader.exec_module(m)
class Tests(unittest.TestCase):
 def test_quota(self):
  m.require_quota([dict(metric='CPU',limit=12,usage=6)],'CPU',6)
  with self.assertRaises(RuntimeError):m.require_quota([dict(metric='CPU',limit=12,usage=7)],'CPU',6)
  with self.assertRaises(RuntimeError):m.require_quota([],'CPU',6)
 def test_treatment(self):
  s=(ROOT/'run.R').read_text()
  self.assertIn("quitar <- 'internet'",s)
  self.assertLess(s.index("quitar <- 'internet'"),s.index('if( PARAM$etapa$dataquality )'))
  self.assertNotIn("quitar <- c('internet','tmobile_app','cmobile_app_trx')",s)
 def test_no_launch_without_credit(self):
  def run(args,**kw):
   if args[1:3]==['projects','describe']:d={'projectNumber':'123'}
   elif args[1:3]==['billing','projects']:d={'billingEnabled':True}
   elif args[1:3]==['compute','project-info']:d={'quotas':[dict(metric='CPUS_ALL_REGIONS',limit=12,usage=0)]}
   elif args[1:3]==['compute','regions']:d={'quotas':[dict(metric=k,limit=999,usage=0) for k in ['N2_CPUS','DISKS_TOTAL_GB','INSTANCES','IN_USE_ADDRESSES']]}
   elif args[1:3]==['compute','images']:d={'status':'READY'}
   elif args[1:3]==['storage','objects']:d={}
   else:raise AssertionError('Mutation attempted: '+str(args))
   return type('R',(),dict(returncode=0,stdout=json.dumps(d),stderr=''))()
  with tempfile.TemporaryDirectory() as t,patch.object(m,'STATE',Path(t)/'state.json'),patch.object(m.subprocess,'run',run),patch('sys.argv',['launch.py','--project','test','--account','test@example.com','--launch']):
   with self.assertRaisesRegex(RuntimeError,'prueba gratuita'):m.main()
   self.assertFalse(m.STATE.exists())
if __name__=='__main__':unittest.main()
