#ifndef SRC_GREP_S21_GREP_H_
#define SRC_GREP_S21_GREP_H_

#define _POSIX_C_SOURCE 200809L
#include <getopt.h>
#include <regex.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/types.h>
#include <unistd.h>

struct s_flags {
  char *name;
  int i_flag;
  int n_flag;
  int v_flag;
  int c_flag;
  int l_flag;
  int h_flag;
  int s_flag;
  int o_flag;
  int has_pattern;
  long line_number;
  char *pattern;
  struct s_files_list *files;
  int files_count;
};

struct s_files_list {
  char *file_name;
  struct s_files_list *next;
};

int add_pattern(struct s_flags *flags, const char *pattern);
int add_pattern_from_file(struct s_flags *flags, const char *file_name);
struct s_files_list *add_file(struct s_files_list *tail, char *file_name);
void destroy_files_list(struct s_files_list *head);
void parse_flags(struct s_flags *flags, int argc, char **argv);
int output_result(char *file_name, struct s_flags *flags, const regex_t *regex,
                  int *found);

#endif  //  SRC_GREP_S21_GREP_H_
