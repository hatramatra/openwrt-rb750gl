"""Exercise the actual controller operation filter against every NAND row."""
from pathlib import Path
import tempfile, subprocess, sys
root = Path(sys.argv[1])
linux, = (root/'build_dir').glob('target-*/linux-ath79_mikrotik/linux-6.*')
raw = linux/'drivers/mtd/nand/raw'
src = (raw/'ams-delta.c').read_text()
guard = src[src.index("static bool rb750gl_allowed"):src.index("static int gpio_nand_exec_op")]
assert src.index('!rb750gl_allowed(op)') < src.index('gpio_nand_ctrl_cs(priv, 1)')
assert 'nand_monolithic_write_page_raw' in src and 'nand_monolithic_read_page_raw' in src
assert 'bbt_options &= ~NAND_BBT_USE_FLASH' in src
assert 'NAND_SKIP_BBTSCAN' not in src
assert 'rb750gl_check_ecc(this)' in src
assert 'ret = chip->ecc.read_page_raw(chip, buf, 1, page);\n\tif (ret)\n\t\treturn ret;' in (raw/'nand_base.c').read_text()
check_id = src[src.index("if (chip->id.data[0]"):src.index("chip->options |= NAND_NO_SUBPAGE_WRITE")]
assert src.index('err = rb750gl_check_ecc(this)') < src.index('err = mtd_device_register')
mock = r"""
#include <assert.h>
#include <stdbool.h>
typedef unsigned char u8;
enum { NAND_OP_CMD_INSTR, NAND_OP_ADDR_INSTR, NAND_OP_DATA_IN_INSTR,
       NAND_OP_DATA_OUT_INSTR, NAND_OP_WAITRDY_INSTR };
enum { NAND_CMD_RESET=255, NAND_CMD_READID=0x90, NAND_CMD_READ0=0,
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
""" + guard + r"""
#include <errno.h>
#define SZ_64M (64*1024*1024)
#define SZ_16K 16384
#define rb750gl_idle(x) (idle)
struct chip { struct { u8 data[2]; } id; int badblockpos; };
struct mtd { int size, erasesize, writesize, oobsize; };
static int check(struct chip *chip, struct mtd *mtd, bool idle) {
    """ + check_id + r"""
    return 0;
}
int main(void) {
    struct mtd good = {SZ_64M, SZ_16K, 512, 16};
    struct chip chip = {{{0xec, 0x76}}, 5};
    for (unsigned id = 0; id <= 0xffff; id++) {
        chip.id.data[0] = id >> 8;
        chip.id.data[1] = id;
        assert(check(&chip, &good, true) == (id == 0xec76 ? 0 : -ENODEV));
    }
    chip.id.data[0] = 0xec; chip.id.data[1] = 0x76;
    assert(check(&chip, &good, false) == -ENODEV);
    struct mtd bad = good;
    bad.size /= 2; assert(check(&chip, &bad, true) == -ENODEV);
    bad = good; bad.erasesize *= 2; assert(check(&chip, &bad, true) == -ENODEV);
    bad = good; bad.writesize *= 4; assert(check(&chip, &bad, true) == -ENODEV);
    bad = good; bad.oobsize *= 4; assert(check(&chip, &bad, true) == -ENODEV);
    chip.badblockpos = 0; assert(check(&chip, &good, true) == -ENODEV);

    u8 address[4]={0};
    struct nand_op_instr i[6]={0};
    struct nand_operation op={false,i,1};
    for (int c=0;c<256;c++) {
        i[0].ctx.cmd.opcode=c;
        assert(rb750gl_allowed(&op)==(c==255||c==0x90||c==0||c==0x50||c==0x70));
    }
    i[0].ctx.cmd.opcode=0;
    i[1].type=NAND_OP_DATA_OUT_INSTR;
    op.ninstrs=2;
    assert(!rb750gl_allowed(&op));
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
        assert(rb750gl_allowed(&op)==valid);
        i[1].ctx.addr.naddrs=2;
        assert(!rb750gl_allowed(&op));
        op.ninstrs=6;
        i[0].ctx.cmd.opcode=0;
        i[1].type=NAND_OP_CMD_INSTR;i[1].ctx.cmd.opcode=0x80;
        i[2].type=NAND_OP_ADDR_INSTR;
        i[2].ctx.addr.naddrs=4;i[2].ctx.addr.addrs=address;
        i[3].type=NAND_OP_DATA_OUT_INSTR;i[3].ctx.data.len=528;
        i[4].ctx.cmd.opcode=0x10;
        i[5].type=NAND_OP_WAITRDY_INSTR;
        assert(rb750gl_allowed(&op)==valid);
        i[0].ctx.cmd.opcode=0x50;
        assert(!rb750gl_allowed(&op));
        i[3].ctx.data.len=16;
        assert(rb750gl_allowed(&op)==valid);
        op.ninstrs=5;
        assert(!rb750gl_allowed(&op));
    }
}
"""
with tempfile.TemporaryDirectory() as t:
    exe=Path(t)/'check'
    subprocess.run(['cc','-Wall','-Werror','-x','c','-','-o',exe],input=mock,text=True,check=True)
    subprocess.run([exe],check=True)
print('Passed 65536 ID pairs, geometry mismatches, 256 read command bytes, page/OOB/erase protection across 131072 rows and first invalid row')
