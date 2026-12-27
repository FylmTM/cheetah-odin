# Makes native/utf8.res of native/utf8.manifest: a Windows resource file, so that no resource compiler is needed to build.
import os, struct
here = os.path.dirname(os.path.abspath(__file__))
native = os.path.join(here, "..", "..", "native")
text = open(os.path.join(native, "utf8.manifest"), "rb").read().replace(b"\r\n", b"\n")
def resource(type, name, data, flags=0, language=0):
    head = struct.pack("<HHHH", 0xFFFF, type, 0xFFFF, name) + struct.pack("<IHHII", 0, flags, language, 0, 0)
    body = struct.pack("<II", len(data), len(head) + 8) + head + data
    return body + b"\0" * (-len(body) % 4)
with open(os.path.join(native, "utf8.res"), "wb") as f:
    f.write(resource(0, 0, b"") + resource(24, 1, text, 0x30, 0x409)) # 24: a manifest. 1: a program's
