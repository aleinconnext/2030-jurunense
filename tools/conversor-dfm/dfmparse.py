import re
class Obj:
    def __init__(s, kind, name, cls):
        s.kind, s.name, s.cls = kind, name, cls
        s.props = []   # list of (name, [raw lines])  raw lines without leading indentation
        s.children = []
    def get(s, n):
        for k, v in s.props:
            if k == n: return v
        return None
    def getv(s, n):
        v = s.get(n)
        if v is None: return None
        return v[0].split(' = ', 1)[1] if len(v) == 1 else None
    def setp(s, n, val):
        for i, (k, v) in enumerate(s.props):
            if k == n:
                s.props[i] = (n, [f'{n} = {val}']); return
        s.props.append((n, [f'{n} = {val}']))
    def delp(s, *names):
        s.props = [(k, v) for k, v in s.props if k not in names]
    def walk(s):
        yield s
        for c in s.children: yield from c.walk()

def parse(text):
    L = [l.rstrip('\r') for l in text.split('\n')]
    i = 0
    def obj():
        nonlocal i
        m = re.match(r'\s*(object|inherited|inline) (\w*):? ?(\w+)', L[i])
        hdr = L[i].strip().split(' ')
        if ':' in L[i]:
            name, cls = L[i].strip().split(' ', 1)[1].split(': ')
            name = name.strip()
        else:
            name, cls = '', hdr[1]
        o = Obj(hdr[0], name, cls.strip()); i += 1
        while True:
            t = L[i].strip()
            if t == 'end':
                i += 1; return o
            if re.match(r'(object|inherited|inline) ', t):
                o.children.append(obj()); continue
            m = re.match(r'([\w\.]+) =\s?(.*)$', t)
            if not m: raise Exception(f'linha {i+1}: {t}')
            pname, val = m.group(1), m.group(2)
            lines = [t]; i += 1
            if val == '{':
                while not L[i].strip().endswith('}'):
                    lines.append(L[i].strip()); i += 1
                lines.append(L[i].strip()); i += 1
            elif val == '(':
                while not L[i].strip().endswith(')'):
                    lines.append(L[i].strip()); i += 1
                lines.append(L[i].strip()); i += 1
            elif val == '<':
                depth = 1
                while depth:
                    s = L[i].strip(); lines.append(s); i += 1
                    if s.endswith('= <'): depth += 1
                    elif s.endswith('>') and (s == 'end>' or s.endswith('end>')): depth -= 1
            elif val == '' or val.endswith(' +'):
                while True:
                    s = L[i].strip(); lines.append(s); i += 1
                    if not s.endswith(' +'): break
            o.props.append((pname, lines))
    while not L[i].strip(): i += 1
    return obj()

def dump(o, ind=0):
    out = []
    p = '  ' * ind
    out.append(f'{p}{o.kind} {o.name}: {o.cls}' if o.name else f'{p}{o.kind} {o.cls}')
    for k, lines in o.props:
        out.append(p + '  ' + lines[0])
        for l in lines[1:]:
            out.append(p + '    ' + l)
    for c in o.children:
        out.extend(dump(c, ind + 1))
    out.append(p + 'end')
    return out
