import struct
def read_dbc(path):
    data = open(path,'rb').read()
    magic, nrec, nfield, recsize, strsize = struct.unpack('<4s4I', data[:20])
    recs=[]
    off=20
    strbase=20+nrec*recsize
    def s(o):
        e=data.index(b'\0', strbase+o); return data[strbase+o:e].decode('utf8','replace')
    for i in range(nrec):
        recs.append(struct.unpack('<%dI'%nfield, data[off:off+recsize]))
        off+=recsize
    return recs, s
