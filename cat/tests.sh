#!/bin/bash

set -u

SUCCESS=0
FAIL=0
COUNTER=0

S21_BIN="./s21_cat"
SYS_BIN="cat"

S21_OUT="s21_cat.out"
SYS_OUT="sys_cat.out"
S21_ERR="s21_cat.err"
SYS_ERR="sys_cat.err"
DIFF_OUT="diff_cat.log"

tests=(
    "FLAGS test_files/test_case_cat.txt"
    "FLAGS test_files/test_case_cat.txt test_files/test_1_cat.txt"
    "FLAGS test_files/test_1_cat.txt test_files/test_2_cat.txt test_files/test_case_cat.txt"
)

flags=(
    "b"
    "e"
    "n"
    "s"
    "t"
    "v"
)

manual=(
    "-s test_files/test_1_cat.txt"
    "-b -e -n -s -t -v test_files/test_1_cat.txt"
    "-b test_files/test_1_cat.txt nofile.txt"
    "-t test_files/test_3_cat.txt"
    "-n test_files/test_2_cat.txt"
    "no_file.txt"
    "-n -b test_files/test_1_cat.txt"
    "-s -n -e test_files/test_4_cat.txt"
    "test_files/test_1_cat.txt -n"
    "-n test_files/test_1_cat.txt"
    "-n test_files/test_1_cat.txt test_files/test_2_cat.txt"
    "-v test_files/test_5_cat.txt"
    "-- test_files/test_5_cat.txt"
    "test_files"
    "-"
)

gnu=(
    "-T test_files/test_1_cat.txt"
    "-E test_files/test_1_cat.txt"
    "-vT test_files/test_3_cat.txt"
    "--number test_files/test_2_cat.txt"
    "--squeeze-blank test_files/test_1_cat.txt"
    "--number-nonblank test_files/test_4_cat.txt"
    "test_files/test_1_cat.txt --number --number"
    "-bnvste test_files/test_6_cat.txt"
)

cleanup() {
    rm -f "$S21_OUT" "$SYS_OUT" "$S21_ERR" "$SYS_ERR" "$DIFF_OUT"
}
trap cleanup EXIT

run_test() {
    local template="$1"
    local var="$2"
    local param="${template//FLAGS/$var}"

    local -a args
    read -r -a args <<< "$param"

    # Подаём пустой stdin, чтобы тесты с '-' или ошибочным fallback не зависали
    "$S21_BIN" "${args[@]}" < /dev/null > "$S21_OUT" 2> "$S21_ERR"
    local s21_rc=$?

    "$SYS_BIN" "${args[@]}" < /dev/null > "$SYS_OUT" 2> "$SYS_ERR"
    local sys_rc=$?

    COUNTER=$((COUNTER + 1))

    local out_ok=0 err_ok=0 rc_ok=0
    cmp -s "$S21_OUT" "$SYS_OUT" && out_ok=1
    # Для ошибок сравниваем факт наличия/отсутствия stderr и нормализуем имя программы
    sed -e "s|^${S21_BIN}: |cat: |" -e "s|^cat: |cat: |" "$S21_ERR" > "${S21_ERR}.norm"
    sed -e "s|^${SYS_BIN}: |cat: |" "$SYS_ERR" > "${SYS_ERR}.norm"
    cmp -s "${S21_ERR}.norm" "${SYS_ERR}.norm" && err_ok=1
    rm -f "${S21_ERR}.norm" "${SYS_ERR}.norm"

    # В GNU/BSD коды возврата при ошибках могут слегка отличаться, но 0 vs не-0 проверять полезно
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

run_section() {
    local title="$1"
    local -n arr="$2"
    local var_fixed="$3"

    FAIL=0
    SUCCESS=0
    COUNTER=0

    echo "^^^^^^^^^^^^^^^^^^^^^^^"
    echo "$title"
    echo "^^^^^^^^^^^^^^^^^^^^^^^"
    printf "\n"

    for item in "${arr[@]}"; do
        run_test "$item" "$var_fixed"
    done

    printf "\n"
    echo "FAILED: $FAIL"
    echo "SUCCESSFUL: $SUCCESS"
    echo "ALL: $COUNTER"
    printf "\n"
}

if [ ! -x "$S21_BIN" ]; then
    echo "Binary $S21_BIN not found or not executable" >&2
    exit 1
fi

run_section "MANUAL TESTS (NORMAL FLAGS)" manual ""

FAIL=0
SUCCESS=0
COUNTER=0

echo "^^^^^^^^^^^^^^^^^^^^^^^"
echo "TESTS WITH NORMAL FLAGS"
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

echo "=== 2 COMBINED PARAMETERS ==="
for var1 in "${flags[@]}"; do
    for var2 in "${flags[@]}"; do
        if [ "$var1" != "$var2" ]; then
            for i in "${tests[@]}"; do
                run_test "$i" "-$var1$var2"
            done
        fi
    done
done

echo "=== 3 COMBINED PARAMETERS ==="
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

run_section "TESTS WITH GNU FLAGS" gnu ""