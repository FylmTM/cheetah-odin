#!/bin/bash
# After `cheetah bind`: a game for each package that calls each of its procedures once, checked by Odin and by Cheetah, so that
# no declaration is of something that isn't there. Needs Python.
cd "$(dirname "$0")/../.." || exit 1
failed=0
for package in animator box2d box3d navigation geometry chunks vehicles statemachines behaviortrees cornerculling; do
	{ python frontend/tools/bound.py $package .build/bound/$package && .build/cheetah.exe check .build/bound/$package; } > .build/bound-$package.txt 2>&1 || { failed=1; cat .build/bound-$package.txt; }
	head -1 .build/bound-$package.txt
done
exit $failed
