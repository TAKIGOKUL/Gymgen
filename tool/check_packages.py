"""Checks every locked package against the public OSV vulnerability database."""
import json, re, sys, urllib.request
lock = open('pubspec.lock').read()
pk = re.findall(r'^  (\w+):\n(?:    .*\n|      .*\n)*?    source: hosted\n    version: "([^"]+)"', lock, re.M)
if not pk:
    sys.exit('No packages found in pubspec.lock')
body = json.dumps({'queries': [{'package': {'name': n, 'ecosystem': 'Pub'}, 'version': v} for n, v in pk]}).encode()
req = urllib.request.Request('https://api.osv.dev/v1/querybatch', body, {'Content-Type': 'application/json'})
res = json.load(urllib.request.urlopen(req, timeout=30))['results']
bad = [(n, v, [x['id'] for x in r['vulns']]) for (n, v), r in zip(pk, res) if r.get('vulns')]
print(f'    {len(pk)} packages checked, {len(bad)} with known problems')
for b in bad:
    print('   ', *b)
sys.exit(bool(bad))
