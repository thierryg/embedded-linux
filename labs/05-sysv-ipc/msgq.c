/*
 * msgq.c - case study 05, part 2: System V message queue with typed messages.
 *
 * The parent sends measurements, then an alarm. The child receives with a
 * negative type, which means "the lowest type first": the alarm is read before
 * the measurements that were sent earlier.
 */
#define _GNU_SOURCE
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ipc.h>
#include <sys/msg.h>
#include <sys/wait.h>
#include <unistd.h>

enum { ALARM = 1, MEASURE = 2, END = 3 };

/* A message: a strictly positive type, then any data. */
struct message {
	long type;
	char text[64];
};

/* Send one message; the size does not include the type. */
static void post(int queue, long type, const char *text)
{
	struct message m = { .type = type };

	snprintf(m.text, sizeof(m.text), "%s", text);
	if (msgsnd(queue, &m, strlen(m.text) + 1, 0) < 0) {
		perror("msgsnd");
		msgctl(queue, IPC_RMID, NULL);
		exit(EXIT_FAILURE);
	}
}

/* Child: read by priority until the END message. */
static int receive(int queue)
{
	struct message m;

	do {
		if (msgrcv(queue, &m, sizeof(m.text), -END, 0) < 0) {
			perror("msgrcv");
			return EXIT_FAILURE;
		}
		printf("type %ld: %s\n", m.type, m.text);
	} while (m.type != END);
	return EXIT_SUCCESS;
}

int main(void)
{
	int status, queue = msgget(IPC_PRIVATE, IPC_CREAT | 0600);
	struct msqid_ds info;
	pid_t pid;

	if (queue < 0) {
		perror("msgget");
		return EXIT_FAILURE;
	}
	post(queue, MEASURE, "temperature 21.5");
	post(queue, MEASURE, "temperature 21.7");
	post(queue, END, "end");
	post(queue, ALARM, "door open");
	msgctl(queue, IPC_STAT, &info);
	printf("%lu messages waiting\n", (unsigned long)info.msg_qnum);
	fflush(stdout);

	pid = fork();
	if (pid == 0) {
		status = receive(queue);
		fflush(stdout);
		_exit(status);
	}
	waitpid(pid, &status, 0);
	msgctl(queue, IPC_RMID, NULL);
	return WIFEXITED(status) ? WEXITSTATUS(status) : EXIT_FAILURE;
}
