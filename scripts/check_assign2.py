from pathlib import Path
import subprocess,re,json,sys,hashlib
root=Path(__file__).resolve().parents[1];out=root/'results/assign2';out.mkdir(parents=True,exist_ok=True)
lab=root/'assign2/program';binary=lab/'lci_linux';binary.chmod(0o755)
def run(path,name,expected):
 p=subprocess.run([str(binary),str(path)],cwd=lab,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=120)
 (out/(name+'.log')).write_text(p.stdout)
 assert p.returncode==0,(name,p.stdout)
 values=[int(x) for x in re.findall(r'(?:evaluated to |Value on line \d+: )(\d+)',p.stdout)]
 assert values==expected,(name,values,expected,p.stdout)
for name,expected in [('mult',[0,1,2,3,6,0,8,100]),('even',[1,0,1,0,1]),('sum',[0,1,3,15,55])]:run(lab/(name+'.lam'),'original-'+name,expected)
def numeral(n):
 result='z'
 for _ in range(n):result='(s '+result+')'
 return result
counts={}
for name in ['mult','even','sum']:
 source=(lab/(name+'.lam')).read_text()
 definitions='\n'.join(line for line in source.splitlines() if '=' in line)
 if name=='mult':
  arguments=[(a,b) for a in range(11) for b in range(11)]
  expressions=['mult '+numeral(a)+' '+numeral(b) for a,b in arguments];expected=[a*b for a,b in arguments]
 elif name=='even':
  expressions=['booltonum (even '+numeral(n)+')' for n in range(33)];expected=[int(n%2==0) for n in range(33)]
 else:
  expressions=['sum '+numeral(n) for n in range(13)];expected=[sum(range(n+1)) for n in range(13)]
 path=out/(name+'-generated.lam');path.write_text(definitions+'\n'+'\n'.join(expressions)+'\n')
 run(path,'generated-'+name,expected);counts[name]=len(expected)
assert re.search(r'mult = fun m -> fun n -> m \(plus n\) z',(lab/'mult.lam').read_text())
assert re.search(r'even = fun n -> n not true',(lab/'even.lam').read_text())
sys.path.insert(0,str(root/'validation/assign2'));from dynamic import check
summary=dict(church_generated_cases=counts,original_cases=18,dynamic=check(),lci_sha256=hashlib.sha256(binary.read_bytes()).hexdigest(),private_grader=False,proof_assistant=False)
(out/'summary.json').write_text(json.dumps(summary,indent=2)+'\n');print(json.dumps(summary))
