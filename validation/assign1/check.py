from pathlib import Path
import sys,json,itertools
sys.path.insert(0,str(Path(__file__).resolve().parents[2]/'assign1'))
from model import matches,valid,evaluate,Stuck
ANY=('any',);NUM=('num',ANY);BOOL=('bool',)
p=('or',('and',('gt',0),('lt',5)),('eq',10))
assert [matches(n,('num',p)) for n in [1,4,10,0,11]]==[True,True,True,False,False]
s=('object',{'a':BOOL,'b':('str',('or',('eq','X'),('eq','Y')))})
for j,expected in [({'a':True,'b':'X'},True),({'a':False,'b':'Y'},True),({'a':0,'b':'X'},False),({'a':False,'b':'X','c':0},False),({'a':False},False),({'a':True,'b':'Z'},False)]:assert matches(j,s)==expected
s=('array',('object',{'x':NUM}))
for j,expected in [([],True),([{'x':0},{'x':1}],True),({'x':0},False),([{'x':0},{'y':0}],False)]:assert matches(j,s)==expected
assert not matches(True,NUM)
assert not matches(1,BOOL)
assert not matches({'x':1},('object',{}))
assert matches({},('object',{}))
assert evaluate([('key','x'),('index',0)],{'x':[5,3]})[0]==5
assert evaluate([('key','x'),('map',None),('key','y')],{'x':[{'y':5},{'y':6}]})[0]==[5,6]
# Independent big evaluator: no runtime frames or small-step calls.
def direct(a,j):
 if not a:return j
 (op,arg),*tail=a
 if op=='key':return direct(tail,j[arg])
 if op=='index':
  if arg<0:raise IndexError(arg)
  return direct(tail,j[arg])
 return [direct(tail,v) for v in j]
# Generate all structurally valid accessors up to depth three for nested schemas.
def accessors(s,depth):
 yield []
 if depth==0:return
 if s[0]=='object':
  for key,child in s[1].items():
   for tail in accessors(child,depth-1):yield [('key',key)]+tail
 if s[0]=='array':
  for tail in accessors(s[1],depth-1):
   for op,arg in [('index',0),('index',1),('map',None)]:yield [(op,arg)]+tail
leafs=[(NUM,[0,1,-1]),(BOOL,[True,False])]
cases=leafs.copy()
for _ in range(3):
 previous=cases[-8:];added=[]
 for s,values in previous:
  values=values[:3]
  added.append((('array',s),[[],*[list(v) for v in itertools.product(values,repeat=2)]]))
  added.append((('object',{'x':s}),[{'x':v} for v in values]))
 cases.extend(added)
checks=out_of_bounds=0
for s,values in cases:
 for a in accessors(s,3):
  assert valid(a,s)
  for value in values:
   assert matches(value,s)
   try:expected=direct(a,value)
   except IndexError:
    out_of_bounds+=1
    try:evaluate(a,value)
    except Stuck:continue
    raise AssertionError('out-of-bounds accessor failed to get stuck')
   assert evaluate(a,value)[0]==expected,(s,a,value)
   checks+=1
assert valid([('index',0)],('array',NUM))
try:evaluate([('index',0)],[])
except Stuck:pass
else:raise AssertionError('missing bounds counterexample')
assert not valid([('key','missing')],('object',{'x':NUM}))
assert not valid([('index',-1)],('array',NUM))
assert not valid([('map',None)],NUM)
out=Path('results/assign1');out.mkdir(parents=True,exist_ok=True)
summary=dict(schema_example_cases=15,generated_successful_evaluations=checks,generated_out_of_bounds_rejections=out_of_bounds,formal_proof_assistant=False,private_grader=False)
(out/'summary.json').write_text(json.dumps(summary,indent=2)+'\n');print(json.dumps(summary))
