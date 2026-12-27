# To be sourced: $version is the Cheetah that the command is written for, as tool/cli/project.odin says, and $sdk the folder it's in.
version=$(sed -n 's/^SDK :: "\([^"]*\)".*/\1/p' "$(dirname "${BASH_SOURCE[0]}")/../tool/cli/project.odin")
sdk=$(cygpath -m "${CHEETAH_SDK:-$(ls -d "$LOCALAPPDATA/PurrNet/Cheetah/purr/$version"-???????????? | tail -1)}")
