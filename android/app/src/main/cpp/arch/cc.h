#ifndef PS_ARCH_CC_H
#define PS_ARCH_CC_H

#include <stdarg.h>
#include <stdint.h>
#include <stdlib.h>
#include <stdio.h>
#include <string.h>
#include <android/log.h>

typedef uint8_t   u8_t;
typedef int8_t    s8_t;
typedef uint16_t  u16_t;
typedef int16_t   s16_t;
typedef uint32_t  u32_t;
typedef int32_t   s32_t;
typedef uintptr_t mem_ptr_t;

#define U32_F "u"
#define S32_F "d"
#define X8_F  "02x"
#define X16_F "04x"
#define X32_F "08x"

#define PACK_STRUCT_STRUCT __attribute__((packed))
#define PACK_STRUCT_FIELD(x) x
#define PACK_STRUCT_FLD_8(x) x
#define PACK_STRUCT_FLD_16(x) x
#define PACK_STRUCT_FLD_32(x) x

#define LWIP_PLATFORM_DIAG(v)  __android_log_print(ANDROID_LOG_DEBUG, "tunstack", v)
#define LWIP_PLATFORM_ASSERT(x) do { \
    __android_log_print(ANDROID_LOG_ERROR, "tunstack", "assert failed: %s", x); \
    abort(); \
  } while (0)

/* ISN entropy for the app-facing TCP side. Not a security boundary: this is a
 * local demo firewall, and the kernel side of every flow is a real socket. */
#define LWIP_RAND() ((u32_t)rand())

#endif /* PS_ARCH_CC_H */
