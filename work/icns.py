import struct,sys,pathlib
def chunk(key,data):
    return key.encode()+struct.pack(">I",len(data)+8)+data
keys="icp4 ic11 icp5 ic12 ic07 ic0d ic08 ic0e ic09 ic10".split()
files=[f"icon_{n}x{n}{suffix}.png" for n in (16,32,128,256,512) for suffix in ("","@2x")]
pathlib.Path(sys.argv[2]).write_bytes(chunk("icns",b"".join(chunk(k,(pathlib.Path(sys.argv[1])/f).read_bytes()) for k,f in zip(keys,files))))
