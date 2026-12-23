#include "s21_cat.h"

int main(int argc, char **argv) {
  struct s_flags flags = {argv[0], 0, 0, 0, 0, 0, 0, 1, NULL, 0, 0};
  struct s_files_list *tail = NULL;

  for (int i = 1; i < argc; i++) {
    if (argv[i][0] == '-' && argv[i][1] != '\0') {
      parse_flags(&flags, argv[i]);
    } else {
      struct s_files_list *node = add_file(tail, argv[i]);
      if (node == NULL) {
        fprintf(stderr, "Error malloc in file-list.\n");
        destroy_files_list(flags.files);
        return 1;
      }
      if (flags.files == NULL) {
        flags.files = node;
      }
      tail = node;
    }
  }

  int status = 0;

  if (flags.files == NULL) {
    status |= output_result("", &flags);
  } else {
    for (struct s_files_list *cur = flags.files; cur != NULL; cur = cur->next) {
      status |= output_result(cur->file_name, &flags);
    }
  }

  destroy_files_list(flags.files);
  return status ? 1 : 0;
}

struct s_files_list *add_file(struct s_files_list *head, char *file_name) {
  struct s_files_list *node = malloc(sizeof(*node));
  if (node == NULL) {
    return NULL;
  }
  node->file_name = file_name;
  node->next = NULL;

  if (head != NULL) {
    struct s_files_list *tmp = head;
    while (tmp->next != NULL) {
      tmp = tmp->next;
    }
    tmp->next = node;
  }
  return node;
}

void parse_flags(struct s_flags *flags, char *flag) {
  if (strlen(flag) > 2 && flag[0] == '-' && flag[1] != '-') {
    char temp[3];
    for (size_t i = 1; flag[i] != '\0'; i++) {
      snprintf(temp, sizeof(temp), "-%c", flag[i]);
      parse_flags(flags, temp);
    }
    return;
  }

  if (strcmp(flag, "-b") == 0 || strcmp(flag, "--number-nonblank") == 0) {
    flags->b_flag = 1;
    flags->n_flag = 1;
  } else if (strcmp(flag, "-e") == 0) {
    flags->v_flag = 1;
    flags->E_flag = 1;
  } else if (strcmp(flag, "-n") == 0 || strcmp(flag, "--number") == 0) {
    flags->n_flag = 1;
  } else if (strcmp(flag, "-s") == 0 || strcmp(flag, "--squeeze-blank") == 0) {
    flags->s_flag = 1;
  } else if (strcmp(flag, "-t") == 0) {
    flags->T_flag = 1;
    flags->v_flag = 1;
  } else if (strcmp(flag, "-v") == 0) {
    flags->v_flag = 1;
  } else if (strcmp(flag, "-T") == 0) {
    flags->T_flag = 1;
  } else if (strcmp(flag, "-E") == 0) {
    flags->E_flag = 1;
  }
}

void destroy_files_list(struct s_files_list *head) {
  while (head != NULL) {
    struct s_files_list *next = head->next;
    free(head);
    head = next;
  }
}

int output_result(char *file_name, struct s_flags *flags) {
  FILE *fp = stdin;
  int close_fp = 0;

  if (file_name[0] != '\0' && strcmp(file_name, "-") != 0) {
    DIR *dir = opendir(file_name);
    if (dir != NULL) {
      fprintf(stderr, "%s: %s: Is a directory\n", flags->name, file_name);
      closedir(dir);
      return 1;
    }

    fp = fopen(file_name, "rb");
    if (fp == NULL) {
      fprintf(stderr, "%s: %s: No such file or directory\n", flags->name,
              file_name);
      return 1;
    }
    close_fp = 1;
  }

  int ch;
  while ((ch = fgetc(fp)) != EOF) {
    unsigned char uch = (unsigned char)ch;

    if (uch == '\n') {
      if (flags->line == 0) {
        if (flags->s_flag == 1 && flags->space) {
          continue;
        }
        flags->space = 1;
      }
      if (flags->n_flag == 1 && flags->b_flag == 0 && flags->line == 0) {
        printf("%6d\t", flags->line_number++);
      }
      if (flags->E_flag == 1) putchar('$');
      putchar('\n');
      flags->line = 0;
      continue;
    }

    if (flags->n_flag == 1 && flags->line == 0) {
      printf("%6d\t", flags->line_number++);
    }
    flags->line = 1;

    if (flags->v_flag == 1) {
      if (flags->T_flag == 0 && uch == '\t') {
        putchar('\t');
      } else {
        unsigned int val = uch;
        if (val > 127) {
          printf("M-");
          if (val >= 160) {
            val = (val < 255) ? (val - 128) : 127;
          } else {
            printf("^");
            val -= 64;
          }
        }
        if (val < 32) {
          printf("^%c", (int)(val + 64));
        } else if (val == 127) {
          printf("^?");
        } else {
          putchar((int)val);
        }
      }
    } else {
      if (flags->T_flag == 1 && uch == '\t') {
        printf("^I");
      } else {
        putchar((int)uch);
      }
    }
    flags->space = 0;
  }

  if (close_fp) {
    fclose(fp);
  }
  return 0;
}
