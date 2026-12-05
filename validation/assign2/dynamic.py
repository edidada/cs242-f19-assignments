"""Small-step dynamic-scope rules, used to check the written derivations."""
def value(e):return e[0] in ('lam','const')
def step(e,env):
 tag=e[0]
 if tag=='var':return env[e[1]]
 if tag=='app':
  function,argument=e[1:]
  if function[0]!='lam':return ('app',step(function,env),argument)
  _,name,body=function
  if value(body):return body
  return ('app',('lam',name,step(body,dict(env,**{name:argument}))),argument)
 if tag=='let':
  _,name,bound,body=e
  if value(body):return body
  return ('let',name,bound,step(body,dict(env,**{name:bound})))
 raise ValueError('final or stuck')
def check():
 D=('const','D');L=('const','L');dummy=('const','*');x=('var','x')
 inner=('app',('lam','x',('lam','q',x)),L)
 original=('app',('lam','x',('app',inner,dummy)),D)
 expected=[('app',('lam','x',('app',('lam','q',x),dummy)),D),
           ('app',('lam','x',('app',('lam','q',D),dummy)),D),
           ('app',('lam','x',D),D),D]
 actual=original
 for next_state in expected:actual=step(actual,{});assert actual==next_state
 actual=('let','x',D,('app',('let','x',L,('lam','q',x)),dummy))
 count=0
 while not value(actual):actual=step(actual,{});count+=1;assert count<10
 assert actual==D
 return dict(dynamic_application_steps=4,dynamic_let_steps=count)
