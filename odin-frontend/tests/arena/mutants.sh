#!/usr/bin/env bash
# Whether arena.sh would notice: the lowered rules with one thing wrong at a time, each of which has to come out different.
# After arena.sh, whose builds and runs it uses.
cd "$(dirname "$0")/../.." || exit 1
sdk=$(cygpath -m "${CHEETAH_SDK:-$(ls -d "$LOCALAPPDATA"/PurrNet/Cheetah/purr/0.52.0-???????????? | tail -1)}")
out=.build/arena
rules=../game-raylib/.build/purr/game.purr
one() { # name, what, by what
    local d=$out/mutants/$1 text; mkdir -p $d/src
    text=$(<$rules)
    [ "$(grep -cF -- "$2" $rules)" = 1 ] || { echo "$1: \`$2\` isn't once in the rules"; return 1; }
    printf '%s\n' "${text/"$2"/"$3"}" > $d/src/game.purr
    "$sdk/bin/purr.exe" unity $d/src -o $d -O2 > $d/log.txt 2>&1 || { cat $d/log.txt; return 1; }
    $out/wire.exe $out/original $d > $d/wire.txt; case $? in 0) ;; 1) echo "$1: noticed on the wire"; return 0 ;; *) echo "wire.exe failed"; return 1 ;; esac
    local dll=$(ls $d/game-*.dll | sort -V | tail -1) f seed mode
    for f in $out/run/*.a; do
        IFS=- read -r seed mode _ <<< "$(basename $f .a)"
        $out/odin/oracle.exe $dll $(($(stat -c %s $f) / 8)) $seed $mode 0 $d/run > /dev/null || return 1
        [ "$(stat -c %s $d/run)" = "$(stat -c %s $f)" ] || { echo "$1: its run stopped halfway"; return 1; }
        cmp -s $f $d/run; case $? in 0) continue ;; 1) ;; *) echo "$1: can't be compared"; return 1 ;; esac
        { echo "$1: noticed in seed $seed $mode at tick $((($(cmp $f $d/run | sed 's/.*\(byte\|char\) \([0-9]*\).*/\2/') + 7) / 8))"; return 0; }
    done
    echo "$1: NOT NOTICED"; return 1
}
jobs=()
while IFS='|' read -r name what by; do one "$name" "$what" "$by" & jobs+=($!); done <<'M'
speed|tuning.player_speed * player.speed|tuning.player_speed + player.speed
bolt|to_2 * tuning.bolt_speed|to_2 * (tuning.bolt_speed + 1.0)
debt|match.spawn_debt += (|match.spawn_debt += 0.1 + (
blade|time.t * 3.2|time.t * 3.3
worth|player.xp += gem.value|player.xp += 2 * gem.value
revive|player.revive >= 1.0|player.revive >= 0.9
sampled|keys.d.pressed|keys.a.pressed
jump|row_5.entity.Snap();|
drawn|[Position] float2 at|float2 at
bound|length <= 1000.0|length <= 100.0
bank|match.gem_bank += worth;|match.gem_bank += 999;
M
failed=0
for j in "${jobs[@]}"; do wait $j || failed=1; done
[ $failed = 0 ] && echo "each of ${#jobs[@]} wrong rules is noticed"
exit $failed
