#!/bin/bash

set -u

S21_BIN="./s21_grep"
LOG_FILE="valgrind_s21_grep.log"

SUCCESS=0
FAIL=0
COUNTER=0

flags=(
    "v"
    "c"
    "l"
    "n"
    "h"
    "o"
    "i"
    "s"
)

tests=(
    "s test_files/test_0_grep.txt FLAGS"
    "for s21_grep.c s21_grep.h Makefile FLAGS"
    "for s21_grep.c FLAGS"
    "-e for -e ^int s21_grep.c s21_grep.h Makefile FLAGS"
    "-e for -e ^int s21_grep.c FLAGS"
    "FLAGS no_file.txt"
    "FLAGS -f no_pattern.txt no_file.txt"
    "-e regex -e ^print s21_grep.c FLAGS -f test_files/test_ptrn_grep.txt"
    "-e while -e void s21_grep.c Makefile FLAGS -f test_files/test_ptrn_grep.txt"
    "-e intel -e int FLAGS test_files/test_7_grep.txt"
    "-e int -e intel FLAGS test_files/test_7_grep.txt"
)

manual=(
    "-n for test_files/test_1_grep.txt test_files/test_2_grep.txt"
    "-n for test_files/test_1_grep.txt"
    "-n -e ^\} test_files/test_1_grep.txt"
    "-c -e / test_files/test_1_grep.txt"
    "-ce ^int test_files/test_1_grep.txt test_files/test_2_grep.txt"
    "-e ^int test_files/test_1_grep.txt"
    "-nivh = test_files/test_1_grep.txt test_files/test_2_grep.txt"
    "-ie INT test_files/test_5_grep.txt"
    "-echar test_files/test_1_grep.txt test_files/test_2_grep.txt"
    "-ne = -e out test_files/test_5_grep.txt"
    "-iv int test_files/test_5_grep.txt"
    "-in int test_files/test_5_grep.txt"
    "-c -l aboba test_files/test_1_grep.txt test_files/test_5_grep.txt"
    "-v test_files/test_1_grep.txt -e ank"
    "-noe ) test_files/test_5_grep.txt"
    "-l for test_files/test_1_grep.txt test_files/test_2_grep.txt"
    "-o -e int test_files/test_4_grep.txt"
    "-e = -e out test_files/test_5_grep.txt"
    "-noe ing -e as -e the -e not -e is test_files/test_6_grep.txt"
    "-e ing -e as -e the -e not -e is test_files/test_6_grep.txt"
    "-c -e . test_files/test_1_grep.txt -e ."
    "-l for no_file.txt test_files/test_2_grep.txt"
    "-e int -si no_file.txt s21_grep.c no_file2.txt s21_grep.h"
    "-si s21_grep.c -f no_pattern.txt"
    "-f test_files/test_3_grep.txt test_files/test_5_grep.txt"
)

cleanup() {
    rm -f "$LOG_FILE"
}
trap cleanup EXIT

run_test() {
    local template="$1"
    local var="$2"
    local param="${template//FLAGS/$var}"

    local -a args
    read -r -a args <<< "$param"

    : > "$LOG_FILE"

    valgrind \
        --leak-check=full \
        --show-leak-kinds=definite,indirect \
        --track-origins=yes \
        --errors-for-leak-kinds=definite,indirect \
        --error-exitcode=42 \
        --log-file="$LOG_FILE" \
        "$S21_BIN" "${args[@]}" < /dev/null > /dev/null 2>&1
    local rc=$?

    local definitely_lost indirectly_lost error_count
    definitely_lost=$(awk '
        /definitely lost:/ {
            gsub(/,/, "", $4)
            sum += $4
        }
        END { print sum + 0 }
    ' "$LOG_FILE")

    indirectly_lost=$(awk '
        /indirectly lost:/ {
            gsub(/,/, "", $4)
            sum += $4
        }
        END { print sum + 0 }
    ' "$LOG_FILE")

    error_count=$(awk '
        /ERROR SUMMARY:/ {
            val = $4
            gsub(/,/, "", val)
            last = val + 0
        }
        END { print last + 0 }
    ' "$LOG_FILE")

    COUNTER=$((COUNTER + 1))
    if [ "$rc" -ne 42 ] && [ "$definitely_lost" -eq 0 ] && [ "$indirectly_lost" -eq 0 ] && [ "$error_count" -eq 0 ]; then
        SUCCESS=$((SUCCESS + 1))
        echo "$COUNTER - Success $param"
    else
        FAIL=$((FAIL + 1))
        echo "$COUNTER - Fail $param (rc=$rc, errors=$error_count, def=$definitely_lost, ind=$indirectly_lost)"
        sed -n '1,35p' "$LOG_FILE" | sed 's/^/    /'
    fi
}

if [ ! -x "$S21_BIN" ]; then
    echo "Binary $S21_BIN not found or not executable" >&2
    exit 1
fi

echo "^^^^^^^^^^^^^^^^^^^^^^^"
echo "MANUAL LEAK TESTS"
echo "^^^^^^^^^^^^^^^^^^^^^^^"
printf "\n"
for i in "${manual[@]}"; do
    run_test "$i" ""
done

printf "\n"
echo "^^^^^^^^^^^^^^^^^^^^^^^"
echo "AUTOTESTS LEAKS"
echo "^^^^^^^^^^^^^^^^^^^^^^^"
printf "\n"

echo "=== 1 PARAMETER ==="
for var1 in "${flags[@]}"; do
    for i in "${tests[@]}"; do
        run_test "$i" "-$var1"
    done
done

echo "=== 2 PARAMETERS ==="
for var1 in "${flags[@]}"; do
    for var2 in "${flags[@]}"; do
        if [ "$var1" != "$var2" ]; then
            for i in "${tests[@]}"; do
                run_test "$i" "-$var1 -$var2"
            done
        fi
    done
done

echo "=== 3 PARAMETERS ==="
for var1 in "${flags[@]}"; do
    for var2 in "${flags[@]}"; do
        for var3 in "${flags[@]}"; do
            if [ "$var1" != "$var2" ] && [ "$var2" != "$var3" ] && [ "$var1" != "$var3" ]; then
                for i in "${tests[@]}"; do
                    run_test "$i" "-$var1 -$var2 -$var3"
                done
            fi
        done
    done
done

echo "=== 4 PARAMETERS ==="
for var1 in "${flags[@]}"; do
    for var2 in "${flags[@]}"; do
        for var3 in "${flags[@]}"; do
            for var4 in "${flags[@]}"; do
                if [ "$var1" != "$var2" ] && [ "$var2" != "$var3" ] \
                && [ "$var1" != "$var3" ] && [ "$var1" != "$var4" ] \
                && [ "$var2" != "$var4" ] && [ "$var3" != "$var4" ]; then
                    for i in "${tests[@]}"; do
                        run_test "$i" "-$var1 -$var2 -$var3 -$var4"
                    done
                fi
            done
        done
    done
done

echo "=== DOUBLE PARAMETER ==="
for var1 in "${flags[@]}"; do
    for var2 in "${flags[@]}"; do
        if [ "$var1" != "$var2" ]; then
            for i in "${tests[@]}"; do
                run_test "$i" "-$var1$var2"
            done
        fi
    done
done

echo "=== TRIPLE PARAMETER ==="
for var1 in "${flags[@]}"; do
    for var2 in "${flags[@]}"; do
        for var3 in "${flags[@]}"; do
            if [ "$var1" != "$var2" ] && [ "$var2" != "$var3" ] && [ "$var1" != "$var3" ]; then
                for i in "${tests[@]}"; do
                    run_test "$i" "-$var1$var2$var3"
                done
            fi
        done
    done
done

printf "\n"
echo "FAILED: $FAIL"
echo "SUCCESSFUL: $SUCCESS"
echo "ALL: $COUNTER"
printf "\n"
