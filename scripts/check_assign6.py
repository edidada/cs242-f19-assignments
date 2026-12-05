from pathlib import Path
import subprocess
root=Path(__file__).resolve().parents[1];src=root/'assign6/program/ocaml/src';out=root/'results/assign6';out.mkdir(parents=True,exist_ok=True)
def run(args,name,cwd=src):
 p=subprocess.run(list(map(str,args)),cwd=cwd,text=True,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,timeout=180)
 (out/(name+'.log')).write_text(p.stdout);assert p.returncode==0,(name,p.stdout);return p.stdout
base=['ocamlfind','ocamlopt','-thread','-package','core']
for m in ['slang','wasm','translate']:
 run([*base,'-c',m+'.mli'],m+'-interface');run([*base,'-c',m+'.ml'],m+'-build')
objects=['slang.cmx','wasm.cmx','translate.cmx']
run([*base,'-linkpkg',*objects,'main.ml','-o',out/'original'],'original-build')
run([out/'original'],'original',cwd=src.parent)
run([*base,'-linkpkg',*objects,root/'validation/assign6/check.ml','-o',out/'independent'],'independent-build')
assert 'PASS' in run([out/'independent'],'independent',cwd=src.parent)
for p in list((root/'assign6/program/wasm/src').glob('*.wat'))+list(out.glob('*.wat')):
 run(['wat2wasm',p,'-o',out/(p.stem+'.wasm')],p.stem+'-wat')
