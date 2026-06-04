import sys, struct

path = sys.argv[1]
data = open(path, 'rb').read()
e_lfanew = struct.unpack_from('<I', data, 0x3C)[0]
assert data[e_lfanew:e_lfanew+4] == b'PE\0\0', "not PE"
coff = e_lfanew + 4
numsec = struct.unpack_from('<H', data, coff+2)[0]
opt = coff + 20
exp_rva, exp_size = struct.unpack_from('<II', data, opt+96)  # PE32 export dir
opt_size = struct.unpack_from('<H', data, coff+16)[0]
sec = opt + opt_size
secs = []
for i in range(numsec):
    off = sec + i*40
    vsz, vaddr, rsz, raddr = struct.unpack_from('<IIII', data, off+8)
    secs.append((vaddr, vsz, raddr, rsz))

def rva2off(rva):
    for vaddr, vsz, raddr, rsz in secs:
        if vaddr <= rva < vaddr + max(vsz, rsz):
            return raddr + (rva - vaddr)
    return None

eo = rva2off(exp_rva)
nnames = struct.unpack_from('<I', data, eo+24)[0]
names_rva = struct.unpack_from('<I', data, eo+32)[0]
no = rva2off(names_rva)
names = []
for i in range(nnames):
    nrva = struct.unpack_from('<I', data, no+i*4)[0]
    o = rva2off(nrva)
    end = data.index(b'\0', o)
    names.append(data[o:end].decode('latin1'))

print("REAL_DLL_EXPORT_NAME_COUNT", nnames)
exp = [l.strip() for l in open('src/proxy/exports.txt', encoding='utf-8').read().splitlines() if l.strip()]
print("EXPORTS_TXT_COUNT", len(exp))
mismatch = 0
firstmis = None
for i, (a, b) in enumerate(zip(exp, names)):
    if a != b:
        mismatch += 1
        if firstmis is None:
            firstmis = (i, a, b)
print("ORDERED_MISMATCHES", mismatch)
if firstmis:
    print("FIRST_MISMATCH idx", firstmis[0])
    print("  exports.txt:", firstmis[1])
    print("  real.dll   :", firstmis[2])
sa, sb = set(exp), set(names)
print("IN_TXT_NOT_DLL", len(sa - sb))
print("IN_DLL_NOT_TXT", len(sb - sa))
