# Test of the hardware info lookup in scripts/pio/prepare.py:
#   python test/prepare.test.py
# Needs Python 3.10 or newer (sys.stdlib_module_names).
# prepare.py cannot be imported without SCons, so just the two functions and the imports of the standard
# library are taken from its syntax tree and executed
import ast
import json
import os
import pathlib
import sys
import tempfile

SCRIPT = pathlib.Path(__file__).resolve().parent.parent / "scripts" / "pio" / "prepare.py"
FUNCTIONS = ("_find_hardware_info", "_hardware_info_check")

fails = 0


def test(name, ok, detail=""):
    global fails
    if not ok:
        fails += 1
    print("{}{}{}".format("ok     " if ok else "FAILED ", name, "" if ok or not detail else " -> " + detail))


def load_functions():
    nodes = []
    for node in ast.parse(SCRIPT.read_text(encoding="utf-8")).body:
        if isinstance(node, ast.Import) and all(a.name.split(".")[0] in sys.stdlib_module_names for a in node.names):
            nodes.append(node)
        elif isinstance(node, ast.ImportFrom) and node.module.split(".")[0] in sys.stdlib_module_names:
            nodes.append(node)
        elif isinstance(node, ast.FunctionDef) and node.name in FUNCTIONS:
            nodes.append(node)
    namespace = {}
    exec(compile(ast.Module(body=nodes, type_ignores=[]), str(SCRIPT), "exec"), namespace)
    missing = [name for name in FUNCTIONS if name not in namespace]
    if missing:
        sys.exit("FAILED missing in prepare.py: " + ", ".join(missing))
    return (namespace[name] for name in FUNCTIONS)


find, check = load_functions()


def entry(pio_env, info=None, **more):
    result = dict(more, build={"pioEnv": pio_env, "featureSet": "esp32-ip"})
    if info is not None:
        result["info"] = info
    return result


def write(folder, name, devices, encoding="utf-8"):
    with open(os.path.join(folder, name), "w", encoding=encoding) as file:
        json.dump({"devices": devices}, file, ensure_ascii=False)


def expect(name, folder, pio_env, expected):
    try:
        actual = find(folder, pio_env)
    except Exception as error:
        test(name, False, repr(error))
        return
    test(name, actual == expected, repr(actual))


def expect_error(name, folder, pio_env, *parts):
    try:
        actual = find(folder, pio_env)
    except ValueError as error:
        test(name, all(part in str(error) for part in parts), str(error))
        return
    except Exception as error:
        test(name, False, repr(error))
        return
    test(name, False, "no error, " + repr(actual))


test("check number without info is 0", check("") == 0)
test("check numbers are those of OpenKNXproducer", check("WIFI") == 30408 and check("LAN") == 5936)
# FNV-1a of this text is 0x352e0000, the lower 15 bits are 0
test("check number 0 becomes 1", check("CTR") == 1, str(check("CTR")))

with tempfile.TemporaryDirectory() as src:
    write(src, "Meter.build.json", [
        entry("release_METER_LAN", "LAN"),
        entry("release_METER_WIFI", "WIFI"),
        entry("release_REG1")])
    expect("info of the entry with this env", src, "release_METER_WIFI", "WIFI")
    expect("release_ and develop_ do not matter", src, "develop_METER_WIFI", "WIFI")
    expect("env without prefix", src, "METER_LAN", "LAN")
    expect("entry without info", src, "release_REG1", "")
    expect("env without entry", src, "release_OTHER", "")

with tempfile.TemporaryDirectory() as src:
    expect("no build JSON", src, "release_REG1", "")
    write(src, "Meter.build.proposal.json", [entry("release_REG1", "A")])
    expect("the proposal is ignored", src, "release_REG1", "")
    write(src, "Meter.build.json", [entry("release_REG1", "B", text="Zähler für Geräte")], "utf-8-sig")
    expect("file with BOM and umlauts", src, "release_REG1", "B")

with tempfile.TemporaryDirectory() as src:
    write(src, "Meter.build.json", [entry("release_X", "A"), entry("develop_X", "B")])
    expect("other prefix is not removed", src, "upload_X", "")
    expect("exact env wins", src, "develop_X", "B")
    expect_error("two infos without exact env", src, "X", "A", "B", "Meter.build.json")

with tempfile.TemporaryDirectory() as src:
    write(src, "Meter.build.json", [entry("release_X", "A"), entry("release_X")])
    expect_error("same env with and without info", src, "release_X", "release_X", "Meter.build.json")

with tempfile.TemporaryDirectory() as src:
    write(src, "Meter.build.json", [entry("release_X", "A"), entry("develop_X", "A")])
    expect("same info twice is not ambiguous", src, "X", "A")

with tempfile.TemporaryDirectory() as src:
    write(src, "Meter.build.json", [])
    write(src, "Shelly.build.json", [])
    expect_error("two build JSON files", src, "release_REG1", "Meter.build.json", "Shelly.build.json")

for name, content in (("invalid JSON", b'{"devices": ['), ("not UTF-8", b'{"devices": "\xe4"}'),
                      ("wrong structure", b'{"devices": [1]}'), ("info is no text", b'{"devices": [{"info": 1, "build": {"pioEnv": "release_REG1"}}]}')):
    with tempfile.TemporaryDirectory() as src:
        pathlib.Path(src, "Meter.build.json").write_bytes(content)
        expect_error(name, src, "release_REG1", "Meter.build.json")

with tempfile.TemporaryDirectory() as src:
    pathlib.Path(src, "Meter.build.json").mkdir()
    expect_error("build JSON is not readable", src, "release_REG1", "Meter.build.json")

print("{} failed".format(fails) if fails else "all ok")
sys.exit(1 if fails else 0)
