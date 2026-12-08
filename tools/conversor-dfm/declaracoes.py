import json, sys
d = json.load(open(sys.argv[1]))
for n, c in d['decl']:
    print(f'    {n}: {c};')
