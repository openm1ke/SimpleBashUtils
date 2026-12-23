#include "s21_grep.h"

static int process_stream(FILE *fp, const char *label, struct s_flags *flags,
                          const regex_t *regex, int *found);

int main(int argc, char **argv) {
  struct s_flags flags = {0};
  flags.name = argv[0];
  flags.line_number = 1;

  parse_flags(&flags, argc, argv);

  if (!flags.has_pattern) {
    if (!flags.s_flag) {
      fprintf(stderr, "Usage: %s [OPTION]... PATTERN [FILE]...\n", flags.name);
    }
    destroy_files_list(flags.files);
    free(flags.pattern);
    return 2;
  }

  int cflags = REG_EXTENDED | (flags.i_flag ? REG_ICASE : 0);
  regex_t regex;
  int reg_err = regcomp(&regex, flags.pattern, cflags);
  if (reg_err != 0) {
    if (!flags.s_flag) {
      char errbuf[256];
      regerror(reg_err, &regex, errbuf, sizeof(errbuf));
      fprintf(stderr, "%s: %s\n", flags.name, errbuf);
    }
    destroy_files_list(flags.files);
    free(flags.pattern);
    return 2;
  }

  int io_error = 0;
  int any_match = 0;
  if (flags.files == NULL) {
    io_error |=
        process_stream(stdin, "(standard input)", &flags, &regex, &any_match);
  } else {
    for (struct s_files_list *cur = flags.files; cur != NULL; cur = cur->next) {
      io_error |= output_result(cur->file_name, &flags, &regex, &any_match);
    }
  }

  regfree(&regex);
  destroy_files_list(flags.files);
  free(flags.pattern);

  if (io_error) {
    return 2;
  }
  return any_match ? 0 : 1;
}

int add_pattern(struct s_flags *flags, const char *pattern) {
  size_t pat_len = strlen(pattern);
  size_t sep_len = flags->has_pattern ? 1 : 0;
  size_t cur_len = flags->pattern ? strlen(flags->pattern) : 0;
  size_t new_len = cur_len + sep_len + pat_len + 1;

  char *resized = realloc(flags->pattern, new_len);
  if (resized == NULL) {
    return -1;
  }
  flags->pattern = resized;

  if (!flags->has_pattern) {
    memcpy(flags->pattern, pattern, pat_len + 1);
    flags->has_pattern = 1;
  } else {
    flags->pattern[cur_len] = '|';
    memcpy(flags->pattern + cur_len + 1, pattern, pat_len + 1);
  }
  return 0;
}

int add_pattern_from_file(struct s_flags *flags, const char *file_name) {
  FILE *fp = fopen(file_name, "rb");
  if (fp == NULL) {
    if (!flags->s_flag) {
      fprintf(stderr, "%s: %s: No such file or directory\n", flags->name,
              file_name);
    }
    return -1;
  }

  char *line = NULL;
  size_t cap = 0;
  ssize_t nread;
  int rc = 0;

  while ((nread = getline(&line, &cap, fp)) != -1) {
    if (nread > 0 && line[nread - 1] == '\n') {
      line[nread - 1] = '\0';
    }
    if (add_pattern(flags, line) != 0) {
      rc = -1;
      break;
    }
  }

  free(line);
  fclose(fp);
  return rc;
}

struct s_files_list *add_file(struct s_files_list *tail, char *file_name) {
  struct s_files_list *node = malloc(sizeof(*node));
  if (node == NULL) {
    return NULL;
  }
  node->file_name = file_name;
  node->next = NULL;

  if (tail != NULL) {
    tail->next = node;
  }
  return node;
}

void destroy_files_list(struct s_files_list *head) {
  while (head != NULL) {
    struct s_files_list *next = head->next;
    free(head);
    head = next;
  }
}

void parse_flags(struct s_flags *flags, int argc, char **argv) {
  int c;
  struct s_files_list *tail = NULL;

  while ((c = getopt(argc, argv, "nicvle:f:hso")) != -1) {
    switch (c) {
      case 'n':
        flags->n_flag = 1;
        break;
      case 'i':
        flags->i_flag = 1;
        break;
      case 'c':
        flags->c_flag = 1;
        break;
      case 'v':
        flags->v_flag = 1;
        break;
      case 'l':
        flags->l_flag = 1;
        break;
      case 'e':
        if (add_pattern(flags, optarg) != 0) {
          fprintf(stderr, "Error allocating pattern buffer.\n");
          destroy_files_list(flags->files);
          free(flags->pattern);
          exit(1);
        }
        break;
      case 'f':
        if (add_pattern_from_file(flags, optarg) != 0) {
          destroy_files_list(flags->files);
          free(flags->pattern);
          exit(2);
        }
        break;
      case 'h':
        flags->h_flag = 1;
        break;
      case 's':
        opterr = 0;
        flags->s_flag = 1;
        break;
      case 'o':
        flags->o_flag = 1;
        break;
      default:
        fprintf(stderr, "Usage: %s [OPTION]... PATTERN [FILE]...\n",
                flags->name);
        destroy_files_list(flags->files);
        free(flags->pattern);
        exit(2);
    }
  }

  while (optind < argc) {
    if (!flags->has_pattern) {
      if (add_pattern(flags, argv[optind++]) != 0) {
        fprintf(stderr, "Error allocating pattern buffer.\n");
        destroy_files_list(flags->files);
        free(flags->pattern);
        exit(1);
      }
      continue;
    }

    struct s_files_list *node = add_file(tail, argv[optind]);
    if (node == NULL) {
      fprintf(stderr, "Error malloc in file-list.\n");
      destroy_files_list(flags->files);
      free(flags->pattern);
      exit(1);
    }
    if (flags->files == NULL) {
      flags->files = node;
    }
    tail = node;
    flags->files_count++;
    optind++;
  }
}

static int process_stream(FILE *fp, const char *label, struct s_flags *flags,
                          const regex_t *regex, int *found) {
  char *line = NULL;
  size_t cap = 0;
  ssize_t nread;
  long line_number = 1;
  long match_count = 0;
  int matched_file = 0;

  while ((nread = getline(&line, &cap, fp)) != -1) {
    if (nread > 0 && line[nread - 1] == '\n') {
      line[nread - 1] = '\0';
    }

    if (flags->o_flag) {
      if (flags->v_flag) {
        /* GNU grep -v -o не печатает фрагменты */
        int exec_rc = regexec(regex, line, 0, NULL, 0);
        if (exec_rc != 0) {
          matched_file = 1;
          if (found != NULL) {
            *found = 1;
          }
          match_count++;
          if (flags->l_flag) {
            break;
          }
        }
      } else {
        const char *cursor = line;
        regmatch_t match;
        int line_matched = 0;

        while (regexec(regex, cursor, 1, &match, 0) == 0) {
          line_matched = 1;
          matched_file = 1;
          if (found != NULL) {
            *found = 1;
          }

          if (!flags->l_flag && !flags->c_flag) {
            int len = (int)(match.rm_eo - match.rm_so);
            if (flags->files_count > 1 && !flags->h_flag) {
              printf("%s:", label);
            }
            if (flags->n_flag) {
              printf("%ld:%.*s\n", line_number, len, cursor + match.rm_so);
            } else {
              printf("%.*s\n", len, cursor + match.rm_so);
            }
          }

          if (match.rm_eo == 0) {
            if (*cursor == '\0') {
              break;
            }
            cursor++;
          } else {
            cursor += match.rm_eo;
          }
        }

        if (line_matched) {
          match_count++;
          if (flags->l_flag) {
            break;
          }
        }
      }
    } else {
      int exec_rc = regexec(regex, line, 0, NULL, 0);
      int is_match = (exec_rc == 0) ? 1 : 0;
      int selected = flags->v_flag ? !is_match : is_match;

      if (selected) {
        matched_file = 1;
        if (found != NULL) {
          *found = 1;
        }
        match_count++;

        if (flags->l_flag) {
          break;
        }
        if (!flags->c_flag) {
          if (flags->files_count > 1 && !flags->h_flag) {
            printf("%s:", label);
          }
          if (flags->n_flag) {
            printf("%ld:%s\n", line_number, line);
          } else {
            printf("%s\n", line);
          }
        }
      }
    }

    line_number++;
  }

  free(line);

  if (flags->l_flag) {
    if (matched_file) {
      printf("%s\n", label);
    }
  } else if (flags->c_flag) {
    if (flags->files_count > 1 && !flags->h_flag) {
      printf("%s:", label);
    }
    printf("%ld\n", match_count);
  }

  return 0;
}

int output_result(char *file_name, struct s_flags *flags, const regex_t *regex,
                  int *found) {
  if (strcmp(file_name, "-") == 0) {
    return process_stream(stdin, "(standard input)", flags, regex, found);
  }

  FILE *fp = fopen(file_name, "rb");
  if (fp == NULL) {
    if (!flags->s_flag) {
      fprintf(stderr, "%s: %s: No such file or directory\n", flags->name,
              file_name);
    }
    return 1;
  }

  int rc = process_stream(fp, file_name, flags, regex, found);
  fclose(fp);
  return rc;
}
