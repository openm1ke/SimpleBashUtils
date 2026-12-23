#!/bin/bash

set -u

SUCCESS=0
FAIL=0
COUNTER=0

S21_BIN="./s21_cat"
LOG_FILE="valgrind_s21_cat.log"

tests=(
    "FLAGS test_files/test_case_cat.txt"
    "FLAGS no_file.txt"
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
    "-t test_files/test_3_cat.txt"
    "-n test_files/test_2_cat.txt"
    "no_file.txt"
    "-n -b test_files/test_1_cat.txt"
    "-s -n -e test_files/test_4_cat.txt"
    "test_files/test_1_cat.txt -n"
    "-n test_files/test_1_cat.txt test_files/test_2_cat.txt"
    "-v test_files/test_5_cat.txt"
    "-bnvste test_files/test_6_cat.txt"
    "test_files"
)

gnu=(
    "-T test_files/test_1_cat.txt"
    "-E test_files/test_1_cat.txt"
    "-vT test_files/test_3_cat.txt"
    "--number test_files/test_2_cat.txt"
    "--squeeze-blank test_files/test_1_cat.txt"
    "--number-nonblank test_files/test_4_cat.txt"
    "test_files/test_1_cat.txt --number --number"
)

cleanup() {
    rm -f "$LOG_FILE"
}
trap cleanup EXIT

run_test() {
    local template="$1"
    local var="$2"
    local param="${template//FLAGS/$var}"

    # Разбиваем аргументы по пробелам предсказуемо (без globbing)
    local -a args
    read -r -a args <<< "$param"

    : > "$LOG_FILE"

    # Подаём пустой stdin, чтобы тесты с несуществующим файлом не зависали в ожидании ввода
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
        sed -n '1,40p' "$LOG_FILE" | sed 's/^/    /'
    fi
}

if [ ! -x "$S21_BIN" ]; then
    echo "Binary $S21_BIN not found or not executable" >&2
    exit 1
fi

echo "^^^^^^^^^^^^^^^^^^^^^^^"
echo "TESTS WITH NORMAL FLAGS"
echo "^^^^^^^^^^^^^^^^^^^^^^^"
printf "\n"
echo "#######################"
echo "MANUAL TESTS"
echo "#######################"
printf "\n"

for i in "${manual[@]}"; do
    run_test "$i" ""
done

printf "\n"
echo "#######################"
echo "AUTOTESTS"
echo "#######################"
printf "\n"
echo "======================="
echo "1 PARAMETER"
echo "======================="
printf "\n"

for var1 in "${flags[@]}"; do
    for i in "${tests[@]}"; do
        run_test "$i" "-$var1"
    done
done

printf "\n"
echo "======================="
echo "2 PARAMETERS"
echo "======================="
printf "\n"

for var1 in "${flags[@]}"; do
    for var2 in "${flags[@]}"; do
        if [ "$var1" != "$var2" ]; then
            for i in "${tests[@]}"; do
                run_test "$i" "-$var1 -$var2"
            done
        fi
    done
done

printf "\n"
echo "======================="
echo "3 PARAMETERS"
echo "======================="
printf "\n"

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

printf "\n"
echo "FAILED: $FAIL"
echo "SUCCESSFUL: $SUCCESS"
echo "ALL: $COUNTER"
printf "\n"

echo "^^^^^^^^^^^^^^^^^^^^^^^"
echo "TESTS WITH GNU FLAGS"
echo "^^^^^^^^^^^^^^^^^^^^^^^"
printf "\n"
FAIL=0
SUCCESS=0
COUNTER=0
echo "======================="
echo "MANUAL TESTS"
echo "======================="
printf "\n"

for i in "${gnu[@]}"; do
    run_test "$i" ""
done

printf "\n"
echo "FAILED: $FAIL"
echo "SUCCESSFUL: $SUCCESS"
echo "ALL: $COUNTER"
printf "\n"