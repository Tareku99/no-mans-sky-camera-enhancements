"""Build both Camera Enhancements variants from the supported Steam installation."""
import argparse
import hashlib
import math
from pathlib import Path
import subprocess
import tempfile
import xml.etree.ElementTree as ET
import zipfile

from lupa.lua54 import LuaRuntime

ROOT = Path(__file__).resolve().parents[1]
CAMERA = "GCCAMERAGLOBALS.GLOBAL"
GAME_VERSION = "7.16"
CAMERA_SHA256 = "6d0b94b2d4e368af1e419b48b1ee7e70988defbe65e73b9fafa84c89bbe17c46"
VARIANTS = {
    "vehicles": ROOT / "camera-enhancements-vehicles.lua",
    "third-person": ROOT / "camera-enhancements-third-person.lua",
}


def run(*command):
    subprocess.run(command, check=True)


def camera_edits(source):
    lua = LuaRuntime(register_eval=False, register_builtins=False)
    # These sources are data tables. Evaluate without access to the standard libraries.
    evaluate = lua.eval("function(s) local env = {}; assert(load(s, nil, 't', env))(); return env.NMS_MOD_DEFINITION_CONTAINER end")
    definition = evaluate(source.read_text(encoding="utf-8"))
    if definition["NMS_VERSION"] != GAME_VERSION or len(definition["MODIFICATIONS"]) != 1:
        raise ValueError(f"{source.name}: unexpected target version or modification count")
    files = definition["MODIFICATIONS"][1]["MBIN_CHANGE_TABLE"]
    if len(files) != 1 or files[1]["MBIN_FILE_SOURCE"] != CAMERA + ".MBIN":
        raise ValueError(f"{source.name}: unexpected game file target")
    edits = {}
    for _, change in files[1]["EXML_CHANGE_TABLE"].items():
        selectors = change["PRECEDING_KEY_WORDS"]
        if len(selectors) != 1 or set(change.keys()) != {"PRECEDING_KEY_WORDS", "VALUE_CHANGE_TABLE"}:
            raise ValueError(f"{source.name}: unsupported change selector")
        for _, pair in change["VALUE_CHANGE_TABLE"].items():
            key = (selectors[1], pair[1])
            if key in edits or len(pair) != 2:
                raise ValueError(f"{source.name}: duplicate or invalid edit for {key}")
            edits[key] = pair[2]
    if not edits:
        raise ValueError(f"{source.name}: no edits")
    return edits


def property_at(tree, section, field):
    groups = tree.findall(f"./Property[@name='{section}']")
    if len(groups) != 1:
        raise ValueError(f"Expected one matching camera section: {section}")
    properties = groups[0].findall(f"./Property[@name='{field}']")
    if len(properties) != 1 or len(properties[0]) or "value" not in properties[0].attrib:
        raise ValueError(f"Expected one scalar at {section}.{field}")
    return properties[0]


def value_matches(actual, expected):
    if actual == expected:
        return True
    try:
        return math.isclose(float(actual), float(expected), rel_tol=1e-6, abs_tol=1e-6)
    except ValueError:
        return False


def build(game, extractor, compiler, output):
    banks = game / "GAMEDATA" / "PCBANKS"
    if not banks.is_dir():
        raise ValueError(f"Game data not found: {banks}")
    all_edits = {variant: camera_edits(source) for variant, source in VARIANTS.items()}
    vehicles = all_edits["vehicles"]
    combined = all_edits["third-person"]
    if not vehicles.items() < combined.items():
        raise ValueError("The third-person variant must include the vehicle settings")

    with tempfile.TemporaryDirectory(prefix="camera-enhancements-") as temporary:
        work = Path(temporary)
        vanilla = work / "vanilla"
        run(extractor, "-U", "--upper", "-f", f"*{CAMERA}.MBIN", "-O", vanilla, banks)
        binary = vanilla / (CAMERA + ".MBIN")
        original = binary.read_bytes()
        if hashlib.sha256(original).hexdigest() != CAMERA_SHA256:
            raise ValueError(f"Camera data differs from the supported {GAME_VERSION} build. Review the schema before updating the expected hash.")
        run(compiler, binary)
        xml = binary.with_suffix(".MXML")
        binary.unlink()
        run(compiler, xml)
        rebuilt = binary.read_bytes()
        if len(rebuilt) != len(original) or any(
            old != new and offset not in {10, 24, 25, 26, 27, 28}
            for offset, (old, new) in enumerate(zip(original, rebuilt))
        ):
            raise ValueError("Vanilla camera data did not round trip through MBINCompiler")

        archives = []
        for variant, edits in all_edits.items():
            variant_dir = work / variant
            variant_dir.mkdir()
            variant_xml = variant_dir / xml.name
            tree = ET.parse(xml)
            for (section, field), value in edits.items():
                property_at(tree, section, field).set("value", value)
            tree.write(variant_xml, encoding="utf-8", xml_declaration=True)
            run(compiler, variant_xml)
            mod_binary = variant_xml.with_suffix(".MBIN")
            variant_xml.unlink()
            run(compiler, mod_binary)

            result = ET.parse(variant_xml)
            vanilla_tree = ET.parse(xml)
            for (section, field), expected in edits.items():
                node = property_at(result, section, field)
                if not value_matches(node.get("value"), expected):
                    raise ValueError(f"{variant}: compiled value differs at {section}.{field}")
                node.set("value", property_at(vanilla_tree, section, field).get("value"))
            if ET.tostring(result.getroot()) != ET.tostring(vanilla_tree.getroot()):
                raise ValueError(f"{variant}: compilation changed fields outside the selected edits")

            archive = work / f"nms-camera-enhancements-{variant}.zip"
            member = f"NMSCameraEnhancements-{variant}/{mod_binary.name}"
            with zipfile.ZipFile(archive, "w") as package:
                package.writestr(zipfile.ZipInfo(member), mod_binary.read_bytes(), zipfile.ZIP_DEFLATED)
            with zipfile.ZipFile(archive) as package:
                if package.namelist() != [member] or package.testzip() is not None:
                    raise ValueError(f"{variant}: package verification failed")
            archives.append(archive)
            print(f"{variant}: verified {len(edits)} edits")

        output.mkdir(parents=True, exist_ok=True)
        sums = []
        for archive in archives:
            data = archive.read_bytes()
            (output / archive.name).write_bytes(data)
            sums.append(f"{hashlib.sha256(data).hexdigest()}  {archive.name}")
        (output / "SHA256SUMS.txt").write_text("\n".join(sums) + "\n", encoding="ascii", newline="\n")


if __name__ == "__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    for option in ("game", "extractor", "compiler", "output"):
        parser.add_argument(f"--{option}", required=True, type=lambda path: Path(path).resolve())
    args = parser.parse_args()
    build(args.game, args.extractor, args.compiler, args.output)
