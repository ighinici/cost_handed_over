#!/usr/bin/env python3
"""Extract plain text from the PDFs in resources/ without any third-party library (no pdftotext, pypdf or pip here).

Usage:  python3 -I tools/pdf_text.py resources/<file>.pdf [out.txt]      (stdout when no out file)
Writes one "=== STREAM n ===" block per text content stream, which is one page in these Word-made PDFs
(stream n is roughly page n-1 after the cover; check the page number printed in the text).
Fallback only: since 9 Dec poppler is installed, prefer `pdftotext -layout` and, for tables of ticks, the Read tool with `pages`.
Limits: handles Flate-compressed streams with literal text strings only. Table cell marks (ticks, symbols) and images are lost,
so the eligibility matrices of COST 089/21 and 094/21 come out empty. Read those from the PDF itself.
Do not copy the extracted text into the docs: summarise it in reference/COST_RULES.md.
"""
import re, sys, zlib
def lit(s):
    out=bytearray(); i=0
    while i<len(s):
        c=s[i]
        if c==92:
            i+=1; c=s[i]
            m={110:10,114:13,116:9,98:8,102:12}
            if c in m: out.append(m[c])
            elif 48<=c<=55:
                j=i; v=0
                while j<len(s) and j<i+3 and 48<=s[j]<=55: v=v*8+s[j]-48; j+=1
                out.append(v&255); i=j-1
            elif c in (10,13): pass
            else: out.append(c)
        else: out.append(c)
        i+=1
    return bytes(out).decode('cp1252','replace')
tok=re.compile(rb'\((?:\\.|[^\\()])*\)|\[|\]|<<|>>|/[^\s/\[\]()<>]+|[-+]?\d*\.?\d+|[A-Za-z\'"*]+',re.S)
def page_text(d):
    lines=[]; cur=''; y=None; stack=[]; inarr=False; arr=[]
    def flush():
        nonlocal cur
        if cur.strip(): lines.append(cur)
        cur=''
    for m in tok.finditer(d):
        t=m.group(0)
        if t.startswith(b'(') :
            # balanced-paren literal found by regex only handles non-nested; ok
            s=lit(t[1:-1])
            if inarr: arr.append(s)
            else: stack.append(s)
        elif t==b'[': inarr=True; arr=[]
        elif t==b']': inarr=False; stack.append(arr)
        elif re.fullmatch(rb'[-+]?\d*\.?\d+',t): 
            if inarr: arr.append(float(t))
            else: stack.append(float(t))
        elif t in (b'TJ',b'Tj'):
            a=stack[-1] if stack else ''
            if isinstance(a,str): a=[a]
            for x in a:
                if isinstance(x,str): cur+=x
                elif x<-250: cur+=' '
            stack=[]
        elif t==b'Tm':
            ny=stack[-1] if len(stack)>=6 and isinstance(stack[-1],float) else None
            if y is None or ny is None or abs(ny-y)>2: flush()
            y=ny; stack=[]
        elif t in (b'Td',b'TD'):
            if len(stack)>=2 and abs(stack[-1])>2: flush()
            stack=[]
        elif t in (b'T*',b"'",b'"'): flush(); stack=[]
        elif t==b'ET': stack=[]
        elif t in (b'BT',): stack=[]
        elif re.fullmatch(rb'[A-Za-z]+',t): stack=[]
    flush()
    return '\n'.join(lines)
def main(argv):
    if len(argv) < 2:
        print(__doc__); return 2
    data = open(argv[1], 'rb').read()
    out = open(argv[2], 'w', encoding='utf8') if len(argv) > 2 else sys.stdout
    n = 0
    for m in re.finditer(rb'stream\r?\n', data):
        s = m.end(); e = data.find(b'endstream', s)
        try:
            d = zlib.decompress(data[s:e])
        except Exception:
            continue
        if b'BT' in d and (b'TJ' in d or b'Tj' in d):
            n += 1
            out.write(f'\n=== STREAM {n} ===\n' + page_text(d) + '\n')
    if out is not sys.stdout:
        out.close()
    return 0


if __name__ == '__main__':
    sys.exit(main(sys.argv))
