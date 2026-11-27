#ifndef PS_ARCH_SYS_ARCH_H
#define PS_ARCH_SYS_ARCH_H

#include <sys/time.h>
#include "arch/cc.h"

/* NO_SYS stubs: lwIP's sys.h references these types even with NO_SYS=1;
 * none of the mailbox/semaphore machinery is compiled or used. */
typedef u32_t sys_prot_t;
typedef int sys_sem_t;
typedef int sys_mbox_t;
typedef int sys_thread_t;

/* Monotonic milliseconds; implemented in tun_stack.c (Task 4). */
u32_t sys_now(void);

#endif /* PS_ARCH_SYS_ARCH_H */
