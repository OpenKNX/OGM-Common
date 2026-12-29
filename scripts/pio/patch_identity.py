Import("env")
import os
import re
import hashlib
import struct
from platformio.proc import exec_command


class C:
    CYAN = "\033[96m"
    GREEN = "\033[92m"
    RED = "\033[91m"
    END = "\033[0m"


# ---------------------------------------------------------------------------
#  OpenKNX identity
#
#  Writes OpenKnxId, application number, application version and firmware
#  revision into the built firmware, so a file says which device it belongs to:
#
#    * RP2040/RP2350: extension tag in the first block of the .uf2, evaluated by
#      the KnxFileTransferClient
#    * ESP32: esp_app_desc_t.reserv1, eight reserved bytes at offset 40 of the .bin.
#      Firmware name and version also replace project_name and version there, which
#      otherwise name the prebuilt Arduino libraries ("libs-project-esp32c3", "1").
#      All of it lives inside segment 0, so the XOR checksum byte and the appended
#      SHA-256 are recomputed. The bootloader and esp_ota_end verify both.
#
#  ESP32 part based on patch_esp32.py by Erkan Colak.
# ---------------------------------------------------------------------------

ESP_IMAGE_MAGIC = 0xE9
APP_DESC_OFF = 32
APP_DESC_MAGIC = 0xABCD5432
STAMP_OFF = 40          # esp_app_desc_t.reserv1[2]
VERSION_OFF = 48        # esp_app_desc_t.version[32]
NAME_OFF = 80           # esp_app_desc_t.project_name[32]
CHECKSUM_SEED = 0xEF


def _define(content, name, width):
    m = re.search(r"#define %s (0x)?([0-9A-Fa-f]{1,%d})" % (name, width), content)
    if m is None:
        raise ValueError("%s not readable from knxprod.h" % name)
    return int(m.group(2), 16 if m.group(1) == "0x" else 10)


def _firmware_revision(content, env):
    m = re.search(r"#define MAIN_FirmwareRevision (\d{1,3})", content)
    if m is None:
        # Old style, read from main.cpp. A custom IDF build points PROJECT_SRC_DIR at .dummy while
        # the IDF libs are compiled, the project's sources are needed then.
        src = env.subst("$PROJECT_SRC_DIR")
        if os.path.basename(src) == ".dummy":
            src = env.GetProjectConfig().get("platformio", "src_dir")
        with open(os.path.join(src, "main.cpp"), "r", encoding="utf-8", errors="replace") as f:
            m = re.search(r"const uint8_t firmwareRevision = ([0-9]+);", f.read())
    if m is None:
        raise ValueError("FirmwareRevision not readable")
    return int(m.group(1))


def read_identity(env):
    """The four identity bytes: OpenKnxId, application number, application version, firmware revision."""
    with open("include/knxprod.h", "r", encoding="utf-8", errors="replace") as f:
        content = f.read()
    return bytes((_define(content, "MAIN_OpenKnxId", 2),
                  _define(content, "MAIN_ApplicationNumber", 3),
                  _define(content, "MAIN_ApplicationVersion", 3),
                  _firmware_revision(content, env)))


def read_firmware_name():
    """Like Information::firmwareName(): FirmwareName, otherwise the OrderNumber, None if both are missing."""
    with open("include/knxprod.h", "r", encoding="utf-8", errors="replace") as f:
        content = f.read()
    for name in ("MAIN_FirmwareName", "MAIN_OrderNumber"):
        m = re.search(r'#define %s "([^"]+)"' % name, content)
        if m is not None:
            return m.group(1)
    return None


def _text32(text):
    """Zero terminated text for a char[32], cut at a character boundary."""
    return text.encode("utf-8")[:31].decode("utf-8", "ignore").encode("utf-8").ljust(32, b"\0")


def patch_uf2(base, identity):
    path = base + ".uf2"
    if not os.path.exists(path):
        command = 'picotool uf2 convert -t elf "' + base + '.elf" "' + path + '"'
        print("  Rebuilding firmware.uf2 from firmware.elf")
        print("  " + command)
        exec_command(command, shell=True)
    with open(path, "rb") as f:
        data = bytearray(f.read())
    data[9] |= 0x80                 # flag: extension tags present
    data[288:292] = b"\x08KNX"      # tag size, tag type
    data[292:296] = identity
    with open(path, "wb") as f:
        f.write(data)
    return path


def _recompute_esp32(data):
    """Return the image with a correct XOR checksum byte and, if present, SHA-256."""
    if data[0] != ESP_IMAGE_MAGIC:
        raise ValueError("not an ESP32 image (magic 0x%02X)" % data[0])
    segments = data[1]
    hash_appended = data[23] == 1

    off = 24
    xor = CHECKSUM_SEED
    for _ in range(segments):
        if off + 8 > len(data):
            raise ValueError("segment table runs past the end of the image")
        (_, seg_len) = struct.unpack("<II", data[off:off + 8])
        off += 8
        if off + seg_len > len(data):
            raise ValueError("a segment declares more data than the image holds")
        for b in data[off:off + seg_len]:
            xor ^= b
        off += seg_len

    cs_off = off + (15 - (off % 16))
    if cs_off >= len(data):
        raise ValueError("no room for the checksum byte")
    data[cs_off] = xor

    if hash_appended:
        if len(data) < 32:
            raise ValueError("image too small for an appended hash")
        data[-32:] = hashlib.sha256(bytes(data[:-32])).digest()
    return data


def patch_esp32(path, identity, name):
    with open(path, "rb") as f:
        data = bytearray(f.read())
    if len(data) < NAME_OFF + 32 or data[0] != ESP_IMAGE_MAGIC:
        raise ValueError("not an ESP32 application image")
    if struct.unpack("<I", data[APP_DESC_OFF:APP_DESC_OFF + 4])[0] != APP_DESC_MAGIC:
        raise ValueError("no application descriptor")
    data[STAMP_OFF:STAMP_OFF + 4] = identity
    if name:
        data[NAME_OFF:NAME_OFF + 32] = _text32(name)
        data[VERSION_OFF:VERSION_OFF + 32] = _text32("%u.%u.%u" % (identity[2] >> 4, identity[2] & 0x0F, identity[3]))
    data = _recompute_esp32(data)
    with open(path, "wb") as f:
        f.write(data)
    return path


def post_program_action(source, target, env):
    # A missing identity is reported, but never fails the build.
    try:
        identity = read_identity(env)
        if env.PioPlatform().name == "espressif32":
            path = patch_esp32(env.subst("$BUILD_DIR/${PROGNAME}.bin"), identity, read_firmware_name())
        else:
            path = patch_uf2(source[0].get_path()[0:-4], identity)
    except (OSError, ValueError) as err:
        print("{}  OpenKNX identity not written: {}{}".format(C.RED, err, C.END))
        return

    print("{}  OpenKNX identity written to {}: {}${:02X}{:02X}, version {}.{}, revision {}{}".format(
        C.GREEN, os.path.basename(path), C.CYAN, identity[0], identity[1], identity[2] >> 4, identity[2] & 0x0F, identity[3], C.END))


env.AddPostAction("buildprog", post_program_action)
