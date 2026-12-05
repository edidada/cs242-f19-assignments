from pathlib import Path
import subprocess,json
root=Path(__file__).resolve().parents[1];lab=root/'assign3/program';src=lab/'src';out=root/'results/assign3';out.mkdir(parents=True,exist_ok=True)
def run(args,name):
 p=subprocess.run(list(map(str,args)),cwd=lab,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=120)
 (out/(name+'.log')).write_text(p.stdout)
 assert p.returncode==0,(name,p.stdout)
 return p.stdout
def compile(inputs,name,packages='core'):
 run(['ocamlfind','ocamlopt','-thread','-linkpkg','-package',packages,'-I',src,*inputs,'-o',out/name],name+'-build')
compile([src/'ngram_impl.ml',src/'karel_impl.ml',root/'validation/assign3/check.ml'],'independent')
assert 'PASS 576' in run([out/'independent'],'independent')
compile([src/'ngram_impl.cmx',src/'ngram.ml'],'ngram','core,core_unix.command_unix,ppx_jane')
compile([src/'karel_impl.cmx',src/'karel.ml'],'karel','core,core_unix.command_unix,ppx_jane')
for text,n,count in [('hamlet.txt',3,20),('hott.txt',2,30)]:
 words=run([out/'ngram',lab/text,'-ngram',n,'-nwords',count],'corpus-'+text).split()
 assert 0<len(words)<=count
p1=run([out/'karel','problem1'],'original-karel-problem1')
assert 'Final state:' in p1 and 'B' not in p1.split('Final state:')[1]
run([out/'karel','problem3','-m',4,'-n',7],'original-karel-problem3')
summary=dict(rolling_window_cases=465,checkerboards=576,seeded_distribution_samples=20000,corpus_cli_cases=2,original_drivers=True,private_grader=False)
(out/'summary.json').write_text(json.dumps(summary,indent=2)+'\n');print(json.dumps(summary))
