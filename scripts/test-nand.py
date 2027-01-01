"""Exercise the actual controller operation filter against every NAND row."""
from pathlib import Path
import tempfile, subprocess, sys
root = Path(sys.argv[1])
linux, = (root/'build_dir').glob('target-*/linux-ath79_mikrotik/linux-6.*')
raw = linux/'drivers/mtd/nand/raw'
src = (raw/'ams-delta.c').read_text()
assert 'priv->readonly' in src and 'op->deassert_wp && priv->readonly' in src
assert 'NAND_ROM' in src and 'priv->readonly |= priv->flash' not in src
assert 'this->ecc.write_oob = rb750gl_write_marker;' in src
assert 'chip->ecc.write_page_raw = nand_monolithic_write_page_raw;' in src
assert 'chip->options |= NAND_NO_SUBPAGE_WRITE;' in src
assert src.index('!rb750gl_allowed(op, priv->flash)')<src.index('gpio_nand_ctrl_cs(priv, 1)')
def fn(name):
 a=src.index('static '+name)
 return src[a:src.index('\n}',a)+2]
assert 'bbt_options &= ~NAND_BBT_USE_FLASH' in src and 'NAND_SKIP_BBTSCAN' not in src
assert 'ret = chip->ecc.read_page_raw(chip, buf, 1, page);\n\tif (ret)\n\t\treturn ret;' in (raw/'nand_base.c').read_text()
prefix = src[src.index('enum rb750gl_flash {'):src.index('};',src.index('enum rb750gl_flash {'))+2] + r"""
#include <assert.h>
#include <stdbool.h>
typedef unsigned char u8;
enum { NAND_OP_CMD_INSTR, NAND_OP_ADDR_INSTR, NAND_OP_DATA_IN_INSTR,
       NAND_OP_DATA_OUT_INSTR, NAND_OP_WAITRDY_INSTR };
enum { NAND_CMD_READSTART=0x30, NAND_CMD_RESET=255, NAND_CMD_READID=0x90, NAND_CMD_READ0=0,
       NAND_CMD_READOOB=0x50, NAND_CMD_STATUS=0x70, NAND_CMD_ERASE1=0x60,
       NAND_CMD_ERASE2=0xd0, NAND_CMD_SEQIN=0x80, NAND_CMD_PAGEPROG=0x10 };
struct nand_op_instr {
    int type;
    struct {
        struct {u8 opcode;} cmd;
        struct {int naddrs; u8 *addrs;} addr;
        struct {int len;} data;
    } ctx;
};
struct nand_operation { bool deassert_wp; struct nand_op_instr *instrs; unsigned ninstrs; };
"""
main = r"""
static void test_part(void) {
    struct nand_chip chip = {.badblockpos=5,.id.len=2};
    struct mtd_info small={SZ_64M,SZ_16K,512,16}, large={SZ_128M,SZ_128K,2048,64};
    for (unsigned id=0; id<=0xffff; id++) {
        chip.id.data[0]=id>>8; chip.id.data[1]=id;
        assert(check(&chip,&small,true)==(id==0xec76 ? 0 : -ENODEV));
    }
    chip=(struct nand_chip){.id={{0x98,0xf1,0x80,0x15,0xf2,0x16,0x08},7}};
    if (part==RB750GL_TOSHIBA_RAW)
        chip=(struct nand_chip){.id={{0x98,0xf1,0,0x15,0x72,0x14,0x02},7}};
    assert(rb750gl_identify(&chip,&large)==part);
    chip.id.len=6;
    assert(check(&chip,&large,true)==-ENODEV);
    chip.id.len=7;
    assert(!check(&chip,&large,true));
    assert(check(&chip,&large,false)==-ENODEV);
    assert(check(&chip,&small,true)==-ENODEV);
    for (unsigned n=0; n<56; n++) {
        chip.id.data[n/8]^=1<<(n%8);
        assert(check(&chip,&large,true)==-ENODEV);
        chip.id.data[n/8]^=1<<(n%8);
    }
    chip.options=NAND_ROW_ADDR_3;
    assert(check(&chip,&large,true)==-ENODEV);
    u8 address[4]={0};
    struct nand_op_instr i[6]={0};
    struct nand_operation op={false,i,1};
    for (int c=0;c<256;c++) {
        i[0].ctx.cmd.opcode=c;
        assert(rb750gl_allowed(&op,part)==(c==255||c==0x90||c==0||c==0x50||c==0x70||c==0x30||(c==0x7a && part==RB750GL_BENAND)));
        assert(rb750gl_allowed(&op,RB750GL_SAMSUNG)==(c==255||c==0x90||c==0||c==0x50||c==0x70));
    }
    i[0].ctx.cmd.opcode=0;
    i[1].type=NAND_OP_DATA_OUT_INSTR;
    op.ninstrs=2;
    assert(!rb750gl_allowed(&op,RB750GL_SAMSUNG));
    op.deassert_wp=true;
    for (int row=0; row<=131072; row++){
        bool valid=row>=512 && row<131072;
        address[1]=row;address[2]=row>>8;address[3]=row>>16;
        op.ninstrs=4;
        i[0].ctx.cmd.opcode=0x60;
        i[1].type=NAND_OP_ADDR_INSTR;
        i[1].ctx.addr.naddrs=3;i[1].ctx.addr.addrs=address+1;
        i[2].type=NAND_OP_CMD_INSTR;i[2].ctx.cmd.opcode=0xd0;
        i[3].type=NAND_OP_WAITRDY_INSTR;
        assert(!rb750gl_allowed(&op,part)); assert(rb750gl_allowed(&op,RB750GL_SAMSUNG)==valid);
        i[1].ctx.addr.naddrs=2;
        assert(!rb750gl_allowed(&op,RB750GL_SAMSUNG));
        op.ninstrs=6;
        i[0].ctx.cmd.opcode=0;
        i[1].type=NAND_OP_CMD_INSTR;i[1].ctx.cmd.opcode=0x80;
        i[2].type=NAND_OP_ADDR_INSTR;
        i[2].ctx.addr.naddrs=4;i[2].ctx.addr.addrs=address;
        i[3].type=NAND_OP_DATA_OUT_INSTR;i[3].ctx.data.len=528;
        i[4].ctx.cmd.opcode=0x10;
        i[5].type=NAND_OP_WAITRDY_INSTR;
        assert(!rb750gl_allowed(&op,part)); assert(rb750gl_allowed(&op,RB750GL_SAMSUNG)==valid);
        i[0].ctx.cmd.opcode=0x50;
        assert(!rb750gl_allowed(&op,RB750GL_SAMSUNG));
        i[3].ctx.data.len=16;
        assert(!rb750gl_allowed(&op,part)); assert(rb750gl_allowed(&op,RB750GL_SAMSUNG)==valid);
        op.ninstrs=5;
        assert(!rb750gl_allowed(&op,RB750GL_SAMSUNG));
    }
    for (unsigned row=0; row<65536; row++) {
        address[0]=address[1]=0; address[2]=row; address[3]=row>>8;
        op.ninstrs=4;
        i[0].type=NAND_OP_CMD_INSTR; i[0].ctx.cmd.opcode=0x60;
        i[1].type=NAND_OP_ADDR_INSTR; i[1].ctx.addr.naddrs=2;
        i[1].ctx.addr.addrs=address+2;
        i[2].type=NAND_OP_CMD_INSTR; i[2].ctx.cmd.opcode=0xd0;
        i[3].type=NAND_OP_WAITRDY_INSTR;
        assert(!rb750gl_allowed(&op,RB750GL_UNKNOWN));
        assert(rb750gl_allowed(&op,part)==(row>=128 && row%64==0));
        assert(!rb750gl_allowed(&op,RB750GL_SAMSUNG));
        i[1].ctx.addr.naddrs=3; assert(!rb750gl_allowed(&op,part));
        op.ninstrs=5; i[0].ctx.cmd.opcode=0x80;
        i[1].ctx.addr.naddrs=4; i[1].ctx.addr.addrs=address;
        i[2].type=NAND_OP_DATA_OUT_INSTR; i[2].ctx.data.len=2112;
        i[3].type=NAND_OP_CMD_INSTR; i[3].ctx.cmd.opcode=0x10;
        i[4].type=NAND_OP_WAITRDY_INSTR;
        assert(!rb750gl_allowed(&op,RB750GL_UNKNOWN));
        assert(rb750gl_allowed(&op,part)==(row>=128));
        assert(!rb750gl_allowed(&op,RB750GL_SAMSUNG));
        op.deassert_wp=false; assert(!rb750gl_allowed(&op,part)); op.deassert_wp=true;
        address[0]=1; assert(!rb750gl_allowed(&op,part)); address[0]=0;
        address[1]=8; assert(!rb750gl_allowed(&op,part)); address[1]=0;
        i[1].ctx.addr.naddrs=5; assert(!rb750gl_allowed(&op,part)); i[1].ctx.addr.naddrs=4;
        i[2].ctx.data.len=2048; assert(!rb750gl_allowed(&op,part));
        i[2].ctx.data.len=64; assert(!rb750gl_allowed(&op,part));
    }
    struct nand_chip c;
    memset(&c,255,sizeof c);
    assert(rb750gl_write_marker(&c,128)==-EOPNOTSUPP);
    c.oob_poi[0]=0;
    for(int j=0;j<65536;j++){
        int r=rb750gl_write_marker(&c,j);
        assert(r==((j%64<2 && j>=128)?0:-EOPNOTSUPP));
    }
    for(int j=1;j<64;j++){
        c.oob_poi[j]=0; assert(rb750gl_write_marker(&c,128)==-EOPNOTSUPP); c.oob_poi[j]=255;
    }
}

int main(void) {
    part=RB750GL_BENAND;
    test_part();
    part=RB750GL_TOSHIBA_RAW;
    test_part();
}
"""
stubs = r"""
#include <errno.h>
#include <string.h>
struct nand_chip {
    u8 data[2048], oob_poi[64];
    struct { u8 data[8]; unsigned len; } id;
    int badblockpos, options;
};
struct mtd_info { int size, erasesize, writesize, oobsize; };
#define SZ_64M (64*1024*1024)
#define SZ_128M (128*1024*1024)
#define SZ_16K 16384
#define SZ_128K 131072
#define NAND_ROW_ADDR_3 1
#define rb750gl_idle(x) idle
#define dev_err(...) ((void)0)
static enum rb750gl_flash part;
static void *memchr_inv(const void *p, int v, int n) {
 const u8 *b=p;
 while(n--) if(b[n]!=v)return (void*)(b+n);
 return NULL;
}
static u8 *nand_get_data_buf(struct nand_chip *chip){return chip->data;}
static int nand_monolithic_write_page_raw(struct nand_chip *chip,u8 *buf,int oob,int page) {
 assert(oob==1 && buf==chip->data && !memchr_inv(buf,255,2048));
 u8 address[4]={0,0,page,page>>8};
 struct nand_op_instr i[5]={0};
 i[0].ctx.cmd.opcode=0x80;
 i[1].type=NAND_OP_ADDR_INSTR;i[1].ctx.addr.naddrs=4;i[1].ctx.addr.addrs=address;
 i[2].type=NAND_OP_DATA_OUT_INSTR;i[2].ctx.data.len=2112;
 i[3].ctx.cmd.opcode=0x10;i[4].type=NAND_OP_WAITRDY_INSTR;
 struct nand_operation op={true,i,5};
 return rb750gl_allowed(&op,part)?0:-EOPNOTSUPP;
}
"""
guard = src[src.index("priv->flash = rb750gl_identify"):src.index("if (priv->readonly)", src.index("priv->flash = rb750gl_identify"))]
check = fn('enum rb750gl_flash rb750gl_identify') + """
static int check(struct nand_chip *chip, struct mtd_info *mtd, bool idle) {
    struct {enum rb750gl_flash flash;} info, *priv=&info;
    """ + guard + """
    return 0;
}
"""
with tempfile.TemporaryDirectory() as d:
 exe=Path(d)/'check'
 subprocess.run(['cc','-Wall','-Werror','-x','c','-','-o',exe],input=prefix+fn('bool rb750gl_allowed')+stubs+fn('int rb750gl_write_marker')+check+main,text=True,check=True)
 subprocess.run([exe],check=True)
print('Passed all Samsung and Toshiba addresses, command filters, marker conversion and RouterBOOT boundaries')
