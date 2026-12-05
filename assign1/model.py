"""Executable model accompanying the written rules; no text/JSON parser is claimed."""
from dataclasses import dataclass


def property_holds(value, predicate):
    op,*args=predicate
    if op=='any':return True
    if op=='eq':return type(value) is type(args[0]) and value==args[0]
    if op=='gt':return type(value) is int and value>args[0]
    if op=='lt':return type(value) is int and value<args[0]
    if op=='and':return all(property_holds(value,p) for p in args)
    if op=='or':return any(property_holds(value,p) for p in args)
    raise ValueError(predicate)


def matches(value,schema):
    kind,*args=schema
    if kind=='num':return type(value) is int and property_holds(value,args[0])
    if kind=='str':return type(value) is str and property_holds(value,args[0])
    if kind=='bool':return type(value) is bool
    if kind=='array':return type(value) is list and all(matches(v,args[0]) for v in value)
    if kind=='object':return type(value) is dict and value.keys()==args[0].keys() and all(matches(value[k],s) for k,s in args[0].items())
    raise ValueError(schema)


def valid(accessor,schema):
    if not accessor:return True
    (op,arg),*tail=accessor
    if op=='key':return schema[0]=='object' and arg in schema[1] and valid(tail,schema[1][arg])
    if op=='index':return type(arg) is int and arg>=0 and schema[0]=='array' and valid(tail,schema[1])
    if op=='map':return schema[0]=='array' and valid(tail,schema[1])
    raise ValueError(accessor)


@dataclass
class Pair:
    accessor: list
    value: object


@dataclass
class Map:
    children: list


class Stuck(Exception):pass


def canonical(accessor,value):
    if accessor and accessor[0][0]=='map' and type(value) is list:
        return Map([canonical(accessor[1:],v) for v in value])
    return Pair(accessor,value)


def final(config):return isinstance(config,Pair) and not config.accessor


def step(config):
    if isinstance(config,Map):
        for i,child in enumerate(config.children):
            if not final(child):
                children=config.children.copy();children[i]=step(child)
                return Map(children)
        return Pair([], [child.value for child in config.children])
    if final(config):raise Stuck('final state does not step')
    (op,arg),*tail=config.accessor;value=config.value
    if op=='key' and type(value) is dict and arg in value:return canonical(tail,value[arg])
    if op=='index' and type(value) is list and type(arg) is int and 0<=arg<len(value):return canonical(tail,value[arg])
    raise Stuck((config.accessor,value))


def evaluate(accessor,value):
    config=canonical(accessor,value);steps=0
    while not final(config):
        config=step(config);steps+=1
        if steps>100000:raise RuntimeError('validation budget exceeded')
    return config.value,steps
