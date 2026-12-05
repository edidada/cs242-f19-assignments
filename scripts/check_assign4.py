from pathlib import Path
import subprocess,json,hashlib,os
root=Path(__file__).resolve().parents[1];lab=root/'assign4';src=lab/'src';out=root/'results/assign4';out.mkdir(parents=True,exist_ok=True)
packages='core,core_unix.command_unix,ppx_jane'
def run(args,name,cwd=src,timeout=120):
 p=subprocess.run(list(map(str,args)),cwd=cwd,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,timeout=timeout)
 (out/(name+'.log')).write_text(p.stdout)
 assert p.returncode==0,(name,p.stdout)
 return p.stdout
base=['ocamlfind','ocamlopt','-thread','-package',packages]
for module in ['ast','runtime_flags']:
 run([*base,'-c',module+'.mli'],module+'-interface')
 run([*base,'-c',module+'.ml'],module+'-build')
run(['menhir','--infer','--ocamlc','ocamlfind ocamlc -package core','grammar.mly'],'menhir')
run(['ocamllex','lexer.mll'],'ocamllex')
modules=['ast','runtime_flags','grammar','lexer','parser','ast_util','typecheck','interpreter']
for module in modules[2:]:
 if (src/(module+'.mli')).is_file():run([*base,'-c',module+'.mli'],module+'-interface')
 run([*base,'-c',module+'.ml'],module+'-build')
run([*base,'-linkpkg',*[m+'.cmx' for m in modules],'main.ml','-o',out/'main'],'main-build')
run([*base,'-linkpkg',*[m+'.cmx' for m in modules],root/'validation/assign4/check.ml','-o',out/'independent'],'independent-build')
assert 'PASS' in run([out/'independent'],'independent')
legacy=root/'.ci/ocaml406/byterun/ocamlrun'
reference=lab/'reference.byte';assert reference.read_bytes()[-12:]==b'Caml1999X011'
legacy_root=legacy.parents[1]
legacy_paths=':'.join(str(legacy_root/'otherlibs'/name) for name in ['unix','systhreads','threads','bigarray','str'])
wrapper=out/'reference.sh';wrapper.write_text('#!/bin/sh\nexport OCAMLLIB="'+str(legacy_root/'stdlib')+'"\nexport CAML_LD_LIBRARY_PATH="'+legacy_paths+'"\nexec "'+str(legacy)+'" "'+str(reference)+'" "$@"\n');wrapper.chmod(0o755)
# Original harness is retained and checked for its actual terminal result.
original=run(['python3',lab/'run_tests.py','--interpreter',out/'main','--ref_interpreter',wrapper],'original-harness',cwd=lab)
assert 'ALL TESTS PASSED!' in original,original
# Compare successful reference output exactly; error strings are not specified by the handout.
cases=list((lab/'tests').glob('*.lam'))+list((lab/'examples').glob('*.lam'))
cases+=list((root/'validation/assign4/programs').glob('*.lam'))
for i,path in enumerate(cases):
 actual=run([out/'main',path,'-v','-t'],f'case-{i}-student',cwd=lab)
 expected=run([wrapper,path,'-v','-t'],f'case-{i}-reference',cwd=lab)
 assert actual.strip().replace('\n\n','\n')==expected.strip().replace('\n\n','\n'),(path,actual,expected)
summary=dict(reference_cases=len(cases),reference_sha256=hashlib.sha256(reference.read_bytes()).hexdigest(),inline_tests=True,legacy_runtime='OCaml 4.06.1 bytecode runtime',private_grader=False)
(out/'summary.json').write_text(json.dumps(summary,indent=2)+'\n');print(json.dumps(summary))
