#!/usr/bin/env bash
# The arena's rules in Odin (../../game-raylib) against those it was ported from (arena/original, Cheetah's own language, untouched):
# the same script of players, inputs, commands and seeds, and every entity's id and every field the same after every tick. The
# Odin one also guesses wrong and rolls back all along. Every event, whom it's for and its number is compared too, and with
# wire/ the schema, the numbers in packets and the schedule.
# The first player's Controls come from keys and a gamepad through each one's own sample, the others' from the script.
# Not compared: a command's refusal but for what it leaves undone,
# and the names, which wire/ writes alike first: playerSpeed and player_speed are one, and so are an enum and its number.
cd "$(dirname "$0")/.." || exit 1
cheetah=.build/cheetah.exe
sdk=${CHEETAH_SDK:-$(ls -d "$LOCALAPPDATA"/PurrNet/Cheetah/purr/0.53.0-???????????? | tail -1)}
sdk=$(cygpath -m "$sdk")
out=.build/arena; mkdir -p $out/run; rm -f .build/arena/run/*.a .build/arena/run/*.b
ticks=${TICKS:-10000}
(cd ../game-raylib && ../odin-frontend/$cheetah lower > /dev/null) || exit 1
build() { # name, sources
    mkdir -p $out/$1
    "$sdk/bin/purr.exe" unity "$2" -o $out/$1 ${LEVEL:--O2} > $out/$1.log 2>&1 || { cat $out/$1.log; return 1; }
    local h=$out/$1/gen/game.h c=$out/$1/gen/game.c
    grep -o 'purr_table arch[0-9]*_[A-Za-z_]*;' $h | sort -u | sed 's/purr_table //; s/;//' | while read -r arch; do
        numbers=$(sed -n "s/^const purr_columns purr_columns_$arch = {\([0-9]*\), \([0-9]*\),.*/\1, \2/p" $c)
        parts=$(grep -o "purr_column_${arch}_[A-Za-z_]* =" $h | sed "s/purr_column_${arch}_//; s/ =//" | grep -v '^entity$\|^scene$' | sort -u | grep -v '^Owner$' | sed "s/.*/PART($arch, &)/" | tr '\n' ' ')
        grep -q "purr_column_${arch}_Owner =" $h && parts="PART($arch, Owner) $parts"
        echo "TABLE($arch, $numbers, $parts)"
    done > $out/$1/rows.h
    clang -std=c11 -O2 -w -D_CRT_SECURE_NO_WARNINGS -I"$sdk/include" -I$out/$1/gen -I$out/$1 -DBANK=$(grep -o -m1 "gem_*[bB]ank" $h) tests/arena/oracle.c -o $out/$1/oracle.exe
}
build original tests/arena/original/game & a=$!
build odin ../game-raylib/.build/purr & b=$!
wait $a && wait $b || exit 1
odin build tests/arena/wire -out:$out/wire.exe && $out/wire.exe $out/original $out/odin || exit 1
library() { ls $out/$1/game-*.dll | sort -V | tail -1; }
failed=0
one() { # seed, mode, guesses wrong
    local f=$out/run/$1-$2-$3
    $out/original/oracle.exe "$(library original)" $ticks $1 $2 0 $f.a > $f.a.txt 2>&1 &
    $out/odin/oracle.exe "$(library odin)" $ticks $1 $2 $3 $f.b > $f.b.txt 2>&1 || { cat $f.b.txt; return 1; }
    wait $! || { cat $f.a.txt; return 1; }
    if cmp -s $f.a $f.b && [ "$(stat -c %s $f.b)" = $((ticks * 8)) ]; then cat $f.b.txt; return 0; fi
    echo "DIFFERENT: seed $1 $2 from tick $(( ($(cmp $f.a $f.b 2>&1 | sed 's/.*\(byte\|char\) \([0-9]*\).*/\2/') + 7) / 8 ))"; cat $f.a.txt $f.b.txt; return 1
}
jobs=()
for run in "1 natural 1" "2 natural 0" "424242 natural 1" "7 immortal 1" "424242 immortal 0" "9 crowd 1" "5 flood 0" "4 together 1"; do one $run & jobs+=($!); done
for j in "${jobs[@]}"; do wait $j || failed=1; done
[ $failed = 0 ] || exit 1
# What the runs are for has to have happened in them
for run in 1-natural 424242-natural 7-immortal 9-crowd 4-together; do grep -q '[1-9][0-9]* ticks run again after [1-9][0-9]* wrong guesses' $out/run/$run-1.b.txt || { echo "seed $run never guessed wrong and went back"; exit 1; }; done
if [ $ticks -ge 5000 ]; then
    grep -q '([1-9][0-9]* banked)' $out/run/5-flood-0.b.txt || { echo "the gems never came to their most"; exit 1; }
    grep -q 'helped up [1-9]' $out/run/4-together-1.b.txt || { echo "nobody was helped up"; exit 1; }
fi
echo "the arena in Odin plays the same as the original"
bash tests/arena/mutants.sh # And would it have been noticed if it didn't?
