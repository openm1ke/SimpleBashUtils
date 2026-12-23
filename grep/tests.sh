#!/bin/bash

set -u

S21_BIN="./s21_grep"
SYS_BIN="grep"

S21_OUT="s21_grep.out"
SYS_OUT="sys_grep.out"
S21_ERR="s21_grep.err"
SYS_ERR="sys_grep.err"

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
)

tests=(
    "s test_files/test_0_grep.txt FLAGS"
    "for s21_grep.c s21_grep.h Makefile FLAGS"
    "for s21_grep.c FLAGS"
    "-e for -e ^int s21_grep.c s21_grep.h Makefile FLAGS"
    "-e for -e ^int s21_grep.c FLAGS"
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
    rm -f "$S21_OUT" "$SYS_OUT" "$S21_ERR" "$SYS_ERR" \
          "${S21_ERR}.norm" "${SYS_ERR}.norm"
}
trap cleanup EXIT

run_test() {
    local template="$1"
    local var="$2"
    local param="${template//FLAGS/$var}"

    local -a args
    read -r -a args <<< "$param"

    "$S21_BIN" "${args[@]}" < /dev/null > "$S21_OUT" 2> "$S21_ERR"
    local s21_rc=$?

    "$SYS_BIN" "${args[@]}" < /dev/null > "$SYS_OUT" 2> "$SYS_ERR"
    local sys_rc=$?

    COUNTER=$((COUNTER + 1))

    local out_ok=0 err_ok=0 rc_ok=0
    cmp -s "$S21_OUT" "$SYS_OUT" && out_ok=1

    sed -e "s|^${S21_BIN}: |grep: |" -e "s|^\./s21_grep: |grep: |" "$S21_ERR" > "${S21_ERR}.norm"
    sed -e "s|^${SYS_BIN}: |grep: |" "$SYS_ERR" > "${SYS_ERR}.norm"
    if [ -s "${SYS_ERR}.norm" ]; then
        [ -s "${S21_ERR}.norm" ] && err_ok=1
    else
        [ ! -s "${S21_ERR}.norm" ] && err_ok=1
    fi

    if [[ " ${args[*]} " == *" -s "* ]] || [[ "$param" == *"s"* && "$param" == *"-"* ]]; then
        err_ok=1
    elif [ -s "${SYS_ERR}.norm" ]; then
        [ -s "${S21_ERR}.norm" ] && err_ok=1
    else
        [ ! -s "${S21_ERR}.norm" ] && err_ok=1
    fi

    if { [ "$s21_rc" -eq 0 ] && [ "$sys_rc" -eq 0 ]; } || { [ "$s21_rc" -ne 0 ] && [ "$sys_rc" -ne 0 ]; }; then
        rc_ok=1
    fi

    if [ "$out_ok" -eq 1 ] && [ "$err_ok" -eq 1 ] && [ "$rc_ok" -eq 1 ]; then
        SUCCESS=$((SUCCESS + 1))
        echo "$COUNTER - Success $param"
    else
        FAIL=$((FAIL + 1))
        echo "$COUNTER - Fail $param (s21_rc=$s21_rc, sys_rc=$sys_rc, out_ok=$out_ok, err_ok=$err_ok)"
        if [ "$out_ok" -eq 0 ]; then
            diff -u "$SYS_OUT" "$S21_OUT" | sed -n '1,20p' | sed 's/^/    /'
        fi
    fi
}

run_combinations() {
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
}

if [ ! -x "$S21_BIN" ]; then
    echo "Binary $S21_BIN not found or not executable" >&2
    exit 1
fi

echo "^^^^^^^^^^^^^^^^^^^^^^^"
echo "MANUAL TESTS"
echo "^^^^^^^^^^^^^^^^^^^^^^^"
printf "\n"
for i in "${manual[@]}"; do
    run_test "$i" ""
done

printf "\n"
echo "^^^^^^^^^^^^^^^^^^^^^^^"
echo "AUTOTESTS"
echo "^^^^^^^^^^^^^^^^^^^^^^^"
printf "\n"
run_combinations

printf "\n"
echo "FAILED: $FAIL"
echo "SUCCESSFUL: $SUCCESS"
echo "ALL: $COUNTER"
printf "\n"
