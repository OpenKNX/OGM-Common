# ESP8266: place the constants (.rodata) of the application and its libraries in the flash.
#
# The linker script of the Arduino core puts all constants into the RAM (80 KB). The texts and tables of the
# OpenKNX modules alone need about 17 KB of it. This script adds them to the flash section of the linker
# script which the core generates for each build. The constants of the core and the SDK stay in the RAM, they
# are also used while the flash is not readable. Exception: the prime numbers of std::unordered_map (1 KB), only
# read when elements are added, never in interrupts.
# Bytes and words in the flash are read by the exception handler of the core (NON32XFER_HANDLER).
#
# It also lets the linker check that the firmware ends in front of the data areas (KNX_FLASH_OFFSET and
# OPENKNX_FLASH_OFFSET), PlatformIO only knows the size of the whole mapped MB.
import os
import re

Import("env")

LD_FILE = os.path.join("$BUILD_DIR", "ld", "local.eagle.app.v6.common.ld")
MARKER = "/* OpenKNX: constants in flash */"

archives = sorted({"lib%s.a" % os.path.basename(env.subst(lb.build_dir)) for lb in env.GetLibBuilders() if lb.dependent})

defines = {d[0]: d[1] for d in env.get("CPPDEFINES", []) if isinstance(d, (tuple, list)) and len(d) == 2}
data_start = min(int(str(defines[name]), 0) for name in ("KNX_FLASH_OFFSET", "OPENKNX_FLASH_OFFSET"))

# The image contains the initialized RAM sections behind the code in the flash (and 4 KB reserve for headers).
SIZE_CHECK = """
ASSERT(_flash_code_end - 0x40200000 + SIZEOF(.text) + SIZEOF(.text1) + SIZEOF(.data) + SIZEOF(.rodata) + 0x1000 <= 0x%X,
  "OpenKNX: the firmware is too large, it overlaps the knx or openknx flash area");
""" % data_start


def rodata_to_flash(target, source, env):
    path = str(target[0])
    with open(path, encoding="utf-8") as file:
        script = file.read()
    if MARKER in script:
        return
    lines = ["    " + MARKER, "    *src*.cpp.o(.rodata .rodata.*)"]
    lines += ["    *%s:*(.rodata .rodata.*)" % archive for archive in archives]
    lines += ["    *libstdc++*.a:hashtable_c++0x.o(.rodata .rodata.*)"]
    # in front of the constructor table in .irom0.text
    script, count = re.subn(
        r"\n(?=[ \t]*\. = ALIGN\(4\);[^\n]*\n(?:[ \t]*/\*[^\n]*\*/[ \t]*\n)*[ \t]*__init_array_start)",
        lambda match: "\n" + "\n".join(lines) + "\n",
        script,
    )
    if count != 1:
        raise RuntimeError("esp8266_rodata_to_flash.py does not fit to the linker script of this core")
    with open(path, "w", encoding="utf-8") as file:
        file.write(script + SIZE_CHECK)


env.Depends(LD_FILE, env.Value([archives, SIZE_CHECK]))
env.AddPostAction(LD_FILE, env.VerboseAction(rodata_to_flash, "Moving constants to flash in $TARGET"))
