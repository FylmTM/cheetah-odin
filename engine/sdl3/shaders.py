"""Builds a folder's shaders for games with SDL3, to be checked in beside their sources' game:

    python engine/sdl3/shaders.py <folder of .hlsl files> <folder for what's built>

Each file has the functions Vertex and Fragment, and becomes name.vertex.dxil and name.fragment.dxil for Direct3D 12 and
name.vertex.spv and name.fragment.spv for Vulkan. The registers are those that SDL_CreateGPUShader's documentation asks for.

It takes Microsoft's dxc: the one that DXC in the environment says, one on the PATH, the newest of the NuGet package
microsoft.direct3d.dxc, or the Windows SDK's (which has no Vulkan). Players and other developers don't need it.
"""
import glob
import os
import shutil
import subprocess
import sys

home = os.path.expanduser("~")


def newest(pattern):
    number = lambda path: [int(n) if n.isdigit() else 0 for part in path.replace("\\", "/").split("/") for n in part.split(".")]
    return max(glob.glob(pattern), key=number, default=None)


def dxc():
    return (os.environ.get("DXC") or shutil.which("dxc")
            or newest(f"{home}/.nuget/packages/microsoft.direct3d.dxc/*/build/native/bin/x64/dxc.exe")
            or newest("C:/Program Files (x86)/Windows Kits/10/bin/*/x64/dxc.exe"))


def main():
    if len(sys.argv) != 3:
        sys.exit(__doc__)
    source, target = sys.argv[1:]
    tool = dxc()
    if not tool:
        sys.exit("shaders: dxc isn't here: set DXC to it")
    files = sorted(glob.glob(f"{source}/*.hlsl"))
    if not files:
        sys.exit(f"shaders: {source} has no .hlsl file")
    os.makedirs(target, exist_ok=True)
    for file in files:
        name = os.path.splitext(os.path.basename(file))[0]
        for stage, profile in (("Vertex", "vs_6_0"), ("Fragment", "ps_6_0")):
            for ending, more in (("dxil", []), ("spv", ["-spirv"])):
                to = f"{target}/{name}.{stage.lower()}.{ending}"
                line = [tool, "-nologo", "-WX", "-Wno-ignored-attributes", *more, "-T", profile, "-E", stage, "-Fo", to, file]
                if subprocess.run(line, stdout=subprocess.DEVNULL).returncode:
                    sys.exit(f"shaders: {file} wasn't built")
    print(f"shaders: {len(files)} in {target}")


main()
