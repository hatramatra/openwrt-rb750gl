"""Verify the RB750GL community firmware and release trust root."""
from pathlib import Path
import lzma, struct, hashlib, subprocess, re, json, os, tarfile, tempfile
import sys
if not __debug__:
    raise RuntimeError('Assertions required')
repo=Path(__file__).resolve().parents[1]
os.chdir(sys.argv[1] if len(sys.argv)>1 else repo/'openwrt')
tree, = Path('build_dir').glob('target-*/linux-ath79_mikrotik')
target = Path('bin/targets/ath79/mikrotik')
host = Path('staging_dir/host/bin')
ramfile, = target.glob('*750gl*initramfs*.bin')
upgrade, = target.glob('*750gl*sysupgrade*.bin')
def verify(b,ram):
    assert struct.unpack_from('>I',b,24)==(0x80060000,)
    typ,off,va,pa,size,mem,flags,align=struct.unpack_from('>8I',b,52)
    assert flags==5 and va==pa==0x80060000 and size==mem
    data=b[off:off+size]
    assert b'RouterBOOT argc=' in data[:0x1880]
    idx=data.index(bytes.fromhex('6d00008000'),0,16000)
    k=lzma.LZMADecompressor(format=lzma.FORMAT_ALONE).decompress(data[idx:])
    kernel=(tree/('vmlinux-initramfs' if ram else 'vmlinux')).read_bytes()
    assert k.startswith(kernel)
    dt=k[len(kernel):]
    assert dt.startswith(bytes.fromhex('d00dfeed')) and b'mikrotik,routerboard-750gl' in dt and b'bootargs' not in dt
    assert b'mikrotik,rb750gl-nand' in dt and dt.count(b'partition@') == 3 and b'linux,ubi' not in dt
    assert b'builder@buildhost' in kernel
    assert b'Toshiba raw SLC' in kernel and b'RB750GL NAND ID' in kernel
    assert b'Toshiba BENAND' in kernel and b'booter protected' in kernel and b'Samsung' in kernel and b'Hamming RAM self-test passed' in kernel
    dtc=next(Path('build_dir').glob('target-*/linux-ath79_mikrotik/linux-6*/scripts/dtc/dtc'))
    dts=subprocess.check_output([dtc,'-q','-I','dtb','-O','dts'],input=dt).decode()
    node=dts.split('nand {')[1].split('};')[0]
    assert 'compatible = "fixed-partitions"' in dts
    for label,offset,size in [('booter',0,0x40000),('kernel',0x40000,0x3c0000),('ubi-install' if ram else 'ubi',0x400000,0)]:
     part=dts.split('partition@%x {' % offset)[1].split('};')[0]
     assert 'label = "%s";' % label in part and ('read-only;' in part) == (offset == 0)
     assert [int(s,0) for s in re.search(r'reg = <([^>]+)>',part)[1].split()]==[offset,size]
     print(label, hex(offset), hex(size), 'ro' if offset==0 else 'rw')
    def cells(prop):
     return [int(s,0) for s in re.search(prop+r' = <([^>]+)>',node)[1].split()]
    g=cells('nce-gpios')[0]
    for pin,num,low in [('nce',0,1),('rdy',12,0),('cle',14,0),('ale',15,0),('nre',16,1),('nwe',17,1)]:
     assert cells(pin+'-gpios')==[g,num,low]
    assert cells('data-gpios')==sum(([g,i,0] for i in range(1,9)),[])
    assert '0x44000' in dts
    for marker in [b'GPIO idle OE=', b'Scanning device for bad blocks', b'Bad eraseblock', b'Hamming RAM self-test failed']:
     assert marker in kernel
    print('ELF',len(b),hashlib.sha256(b).hexdigest())
    if not ram:
        assert len(b)<=3350528
        return
    return lzma.LZMADecompressor(format=lzma.FORMAT_ALONE).decompress(k[k.index(bytes.fromhex('6d00001000ffffffffffffffff')):])

archive=verify(ramfile.read_bytes(),True)
meta=json.loads(subprocess.check_output([host/'fwtool','-i','-',upgrade]))
assert meta['rb750gl_benand']==meta['rb750gl_toshiba_raw']==1
assert meta['compat_version']=='1.1' and 'mikrotik,routerboard-750gl' in meta['new_supported_devices']
print(meta['version'])
assert (next(tree.glob('linux-6*/.vermagic'))).read_text().strip()=='1bbbaa922fe90f4fb3d9ac6629c8105f'
with tarfile.open(upgrade) as t:
    k=t.extractfile('sysupgrade-mikrotik_routerboard-750gl/kernel').read()
    verify(k,False)
    fs=t.extractfile('sysupgrade-mikrotik_routerboard-750gl/root').read()
assert fs[:4]==b'hsqs'
with tempfile.TemporaryDirectory() as d:
    image=Path(d)/'fs'
    image.write_bytes(fs)
    def read(name):
        return subprocess.check_output([host/'unsquashfs4','-cat',image,name])
    for name in ('lib/upgrade/platform.sh','etc/board.d/05_compat-version','etc/board.d/02_network'):
        expected=(Path('target/linux/ath79/mikrotik/base-files')/name).read_bytes()
        assert expected in archive and read(name)==expected,name
    def cpio_entries(data):
        # Linux initramfs uses the newc format.
        i=0
        while i<len(data):
            if data[i]==0:
                i+=1
                continue
            assert data[i:i+6] in (b'070701',b'070702')
            n=int(data[i+94:i+102],16)
            size=int(data[i+54:i+62],16)
            path=data[i+110:i+109+n].decode().removeprefix('./')
            start=(i+110+n+3)&~3
            yield path,data[start:start+size]
            i=(start+size+3)&~3
    entries=dict(cpio_entries(archive))
    root=Path(d)/'root'
    subprocess.run([host/'unsquashfs4','-no-progress','-no-xattrs','-d',root,image,'etc'],check=True,stdout=subprocess.DEVNULL)
    flash={str(p.relative_to(root)):p.read_bytes() for p in (root/'etc').rglob('*') if not p.is_symlink() and p.is_file()}
    for files in (entries,flash):
        assert files['etc/apk/keys/public-key.pem']==(repo/'public-key.pem').read_bytes()
        assert files['etc/apk/repositories.d/distfeeds.list']==(repo/'distfeeds.list').read_bytes()
        assert files["etc/rb750gl-release"]==(repo/'rb750gl-release').read_bytes()
        assert files['etc/shadow'].startswith(b'root::')
        assert not any(n.endswith('/authorized_keys') or n.endswith('_host_key') or n.endswith('/private-key.pem') or n=='etc/config/network' for n in files)
        assert not any(b'-----BEGIN ' in data and b'PRIVATE KEY-----' in data for name,data in files.items() if name.startswith('etc/') and not name.startswith('etc/ssl/'))
    for marker in (b'rb750gl_toshiba_image',b'rb750gl_toshiba_raw',b'kernel readback failed',b'3350528',b'ecc_strength=8',b'bad_blocks=0'):
        assert marker in entries['lib/upgrade/platform.sh']
    for tool in ('usr/bin/jsonfilter','usr/bin/fwtool','usr/bin/sha256sum'):
        assert tool in entries,tool
    platform=entries['lib/upgrade/platform.sh'].decode()
    check=(repo/'check-nand.sh').read_text()
    layout=check[check.index('rb750gl_partition()'):check.index('rb750gl_check_nand()')]
    assert layout in platform
    chip_checks=check[check.index('rb750gl_check_nand()'):check.index('bad_blocks=0 ecc_failures=0')]
    assert chip_checks+'bad_blocks=0 ecc_failures=0' in platform
    assert read('lib/upgrade/platform.sh')==entries['lib/upgrade/platform.sh']
    yafut=read('usr/bin/yafut')
    assert b'Linux Hamming byte order' in yafut and yafut in archive
    manifest=next(target.glob('*750gl*.manifest')).read_text()
    for pkg in ('luci-ssl','uhttpd','ca-bundle','yafut'):
        assert pkg+' - ' in manifest
    for pkg in ("kmod-wireguard", "wireguard-tools", "luci-proto-wireguard"):
        assert pkg+" - " not in manifest
    print('Both images verified, including NAND guard, public key and package feeds.')
