from pathlib import Path
import subprocess,json
root=Path(__file__).resolve().parents[1]
lab=root/'lab1/starter';out=root/'results/lab1';out.mkdir(parents=True,exist_ok=True)
def run(args,name,input=None):
 p=subprocess.run(list(map(str,args)),cwd=lab,input=input,text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=60)
 (out/(name+'.log')).write_text(p.stdout)
 assert p.returncode==0,(name,p.stdout)
 return p.stdout
def compile(files,target):
 run(['ocamlfind','ocamlopt','-thread','-linkpkg','-package','core',*files,'-o',out/target],target+'-build')
compile(['exercise1.ml'],'exercise1');compile(['exercise2.ml'],'exercise2')
run([out/'exercise1'],'original-exercise1');run([out/'exercise2'],'original-exercise2')
compile(['exercise1.cmx','exercise2.cmx',root/'validation/lab1/check.ml'],'check')
assert 'PASS' in run([out/'check'],'independent')
compile(['exercise1.cmx',root/'validation/lab1/io.ml'],'io')
for n in [0,1,3,5,16,100]:
 expected=''.join('fizzbuzz\n' if i%15==0 else 'fizz\n' if i%3==0 else 'buzz\n' if i%5==0 else '' for i in range(n))
 assert run([out/'io','fizz',n],f'fizz-{n}')==expected
assert run([out/'io','password'],'password',input='wrong\nPassword\npassword\nunused\n')=='accepted\n'
(out/'summary.json').write_text(json.dumps(dict(gcd_pairs=10201,substring_cases=225,fizz_cases=6,password_cases=1,original_assertions=True,private_grader=False),indent=2)+'\n')
