// netlock CMD...: run CMD so that it and its descendants can open TCP connections
// to loopback only. The supervisor connects a socket of its own, using its own copy of
// the address, and installs it in the caller, so the caller cannot change the address after the check.
#define _GNU_SOURCE
#include <arpa/inet.h>
#include <errno.h>
#include <fcntl.h>
#include <linux/audit.h>
#include <linux/filter.h>
#include <linux/seccomp.h>
#include <netinet/in.h>
#include <poll.h>
#include <signal.h>
#include <stddef.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/ioctl.h>
#include <sys/prctl.h>
#include <sys/socket.h>
#include <sys/syscall.h>
#include <sys/uio.h>
#include <sys/un.h>
#include <sys/wait.h>
#include <unistd.h>
#ifndef SYS_pidfd_getfd
#define SYS_pidfd_getfd 438
#endif
#define NR offsetof(struct seccomp_data, nr)
#define ARG(i) (offsetof(struct seccomp_data, args) + 8 * (i))
#define LD(o) BPF_STMT(BPF_LD | BPF_W | BPF_ABS, o)
#define EQ(v, t, f) BPF_JUMP(BPF_JMP | BPF_JEQ | BPF_K, v, t, f)
#define RET(v) BPF_STMT(BPF_RET | BPF_K, v)
#define DENY RET(SECCOMP_RET_ERRNO | EACCES)
#define ALLOW RET(SECCOMP_RET_ALLOW)
#define DENY_NR(n) EQ(n, 0, 1), DENY
#define NO_FASTOPEN(n, a) EQ(n, 0, 4), LD(ARG(a)), BPF_JUMP(BPF_JMP | BPF_JSET | BPF_K, 0x20000000, 0, 1), DENY, ALLOW
static struct sock_filter code[] = {
  LD(offsetof(struct seccomp_data, arch)), EQ(AUDIT_ARCH_X86_64, 1, 0), RET(SECCOMP_RET_KILL_PROCESS),
  LD(NR), BPF_JUMP(BPF_JMP | BPF_JGE | BPF_K, 0x40000000, 0, 1), DENY,
  EQ(SYS_connect, 0, 1), RET(SECCOMP_RET_USER_NOTIF),
  DENY_NR(SYS_ptrace), DENY_NR(SYS_process_vm_writev), DENY_NR(SYS_pidfd_getfd),
  DENY_NR(425), DENY_NR(426), DENY_NR(427), // io_uring
  NO_FASTOPEN(SYS_sendto, 3), NO_FASTOPEN(SYS_sendmsg, 2), NO_FASTOPEN(SYS_sendmmsg, 3),
  EQ(SYS_socket, 1, 0), ALLOW,
  LD(ARG(0)), EQ(AF_UNIX, 0, 1), ALLOW, EQ(AF_NETLINK, 0, 1), ALLOW,
  EQ(AF_INET, 2, 0), EQ(AF_INET6, 1, 0), DENY,
  LD(ARG(1)), BPF_STMT(BPF_ALU | BPF_AND | BPF_K, 0xf), EQ(SOCK_STREAM, 1, 0), DENY,
  LD(ARG(2)), EQ(0, 1, 0), EQ(IPPROTO_TCP, 0, 1), ALLOW, DENY,
};
static void die(const char *m) { perror(m); exit(125); }
static int allowed(struct sockaddr_storage *a, socklen_t n) {
  if (n < sizeof(sa_family_t)) return 0;
  if (a->ss_family == AF_UNIX || a->ss_family == AF_UNSPEC || a->ss_family == AF_NETLINK) return 1;
  if (a->ss_family == AF_INET && n >= sizeof(struct sockaddr_in)) {
    uint32_t ip = ntohl(((struct sockaddr_in *)a)->sin_addr.s_addr);
    return ip >> 24 == 127 || ip == 0;
  }
  if (a->ss_family == AF_INET6 && n >= 24) {
    struct in6_addr *i = &((struct sockaddr_in6 *)a)->sin6_addr;
    return IN6_IS_ADDR_LOOPBACK(i) || IN6_IS_ADDR_UNSPECIFIED(i) || (IN6_IS_ADDR_V4MAPPED(i) && i->s6_addr[12] == 127);
  }
  return 0;
}
static int serve(int lfd, struct seccomp_notif *q) {
  struct sockaddr_storage a; memset(&a, 0, sizeof a);
  socklen_t n = q->data.args[2];
  if (n > sizeof a) return -EINVAL;
  struct iovec l = {&a, n}, r = {(void *)q->data.args[1], n};
  if (process_vm_readv(q->pid, &l, 1, &r, 1, 0) != (ssize_t)n) return -EFAULT;
  if (ioctl(lfd, SECCOMP_IOCTL_NOTIF_ID_VALID, &q->id)) return -ENOENT;
  if (!allowed(&a, n)) return -ENETUNREACH;
  // Connect a new socket here and install it over the caller's descriptor. The
  // caller's socket options, other than non-blocking and close-on-exec, are lost.
  if (a.ss_family != AF_UNIX && a.ss_family != AF_INET && a.ss_family != AF_INET6) return -EAFNOSUPPORT;
  int fd = (int)q->data.args[0], type = SOCK_STREAM; char p[96], line[512]; unsigned fl = 0;
  snprintf(p, sizeof p, "/proc/%d/fdinfo/%d", q->pid, fd);
  FILE *f = fopen(p, "r"); if (!f) return -EBADF;
  while (fgets(line, sizeof line, f)) if (sscanf(line, "flags: %o", &fl) == 1) break;
  fclose(f);
  unsigned long ino = 0, x; unsigned t;
  snprintf(p, sizeof p, "/proc/%d/fd/%d", q->pid, fd);
  ssize_t k = readlink(p, line, sizeof line - 1); if (k < 0) return -EBADF;
  line[k] = 0; if (sscanf(line, "socket:[%lu]", &ino) != 1) return -ENOTSOCK;
  if (a.ss_family == AF_UNIX) {
    if (!(f = fopen("/proc/net/unix", "r"))) return -EACCES;
    while (fgets(line, sizeof line, f))
      if (sscanf(line, "%*[^:]: %*x %*x %*x %x %*x %lu", &t, &x) == 2 && x == ino) type = t;
    fclose(f);
    snprintf(p, sizeof p, "/proc/%d/cwd", q->pid); if (chdir(p)) return -EACCES;
  }
  int s = socket(a.ss_family, type | SOCK_CLOEXEC, 0); if (s < 0) return -errno;
  struct timeval tv = {5, 0}; setsockopt(s, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof tv);
  if (connect(s, (struct sockaddr *)&a, n)) { int e = errno; close(s); return e == EINPROGRESS || e == EAGAIN ? -ETIMEDOUT : -e; }
  tv.tv_sec = 0; setsockopt(s, SOL_SOCKET, SO_SNDTIMEO, &tv, sizeof tv);
  if (fl & O_NONBLOCK) fcntl(s, F_SETFL, O_NONBLOCK);
  struct { __u64 id; __u32 flags, srcfd, newfd, newfd_flags; } add = {q->id, 1, s, fd, fl & O_CLOEXEC};
  int rc = ioctl(lfd, _IOW('!', 3, add), &add) < 0 ? -errno : 0;
  close(s); return rc;
}
int main(int c, char **v) {
  if (c < 2) return 125;
  int sp[2]; if (socketpair(AF_UNIX, SOCK_STREAM, 0, sp)) die("socketpair");
  pid_t kid = fork(); if (kid < 0) die("fork");
  char b = 0, ctl[CMSG_SPACE(sizeof(int))]; struct iovec io = {&b, 1};
  struct msghdr m = {.msg_iov = &io, .msg_iovlen = 1, .msg_control = ctl, .msg_controllen = sizeof ctl};
  if (!kid) {
    struct sock_fprog prog = {sizeof code / sizeof *code, code};
    if (prctl(PR_SET_NO_NEW_PRIVS, 1, 0, 0, 0)) die("no_new_privs");
    int l = syscall(SYS_seccomp, SECCOMP_SET_MODE_FILTER, SECCOMP_FILTER_FLAG_NEW_LISTENER, &prog); if (l < 0) die("seccomp");
    struct cmsghdr *h = CMSG_FIRSTHDR(&m); h->cmsg_level = SOL_SOCKET; h->cmsg_type = SCM_RIGHTS; h->cmsg_len = CMSG_LEN(sizeof(int));
    memcpy(CMSG_DATA(h), &l, sizeof l);
    if (sendmsg(sp[1], &m, 0) != 1) die("sendmsg");
    close(l); close(sp[0]); close(sp[1]); execvp(v[1], v + 1); die(v[1]);
  }
  prctl(PR_SET_DUMPABLE, 0); close(sp[1]);
  if (recvmsg(sp[0], &m, 0) != 1) { waitpid(kid, 0, 0); return 125; }
  int l; memcpy(&l, CMSG_DATA(CMSG_FIRSTHDR(&m)), sizeof l);
  int st, done = 0;
  for (;;) { // serve until every filtered process has exited, but return when CMD does
    struct pollfd pf = {l, POLLIN, 0};
    poll(&pf, 1, 100);
    if (pf.revents & POLLIN) {
      struct seccomp_notif q; memset(&q, 0, sizeof q);
      if (!ioctl(l, SECCOMP_IOCTL_NOTIF_RECV, &q)) {
        struct seccomp_notif_resp r = {.id = q.id}; int e = serve(l, &q);
        r.error = e; ioctl(l, SECCOMP_IOCTL_NOTIF_SEND, &r);
      }
    } else if (pf.revents & POLLHUP) { if (!done) waitpid(kid, &st, 0); break; }
    if (!done && waitpid(kid, &st, WNOHANG) == kid) { done = 1; break; }
  }
  return WIFEXITED(st) ? WEXITSTATUS(st) : 128 + WTERMSIG(st);
}
