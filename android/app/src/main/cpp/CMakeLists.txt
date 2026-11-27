cmake_minimum_required(VERSION 3.22.1)
project(tunstack C)

set(LWIP_DIR ${CMAKE_CURRENT_SOURCE_DIR}/lwip)

add_library(tunstack SHARED
    tun_stack.c
    ${LWIP_DIR}/core/init.c
    ${LWIP_DIR}/core/mem.c
    ${LWIP_DIR}/core/memp.c
    ${LWIP_DIR}/core/netif.c
    ${LWIP_DIR}/core/pbuf.c
    ${LWIP_DIR}/core/stats.c
    ${LWIP_DIR}/core/sys.c
    ${LWIP_DIR}/core/def.c
    ${LWIP_DIR}/core/inet_chksum.c
    ${LWIP_DIR}/core/ip.c
    ${LWIP_DIR}/core/timeouts.c
    ${LWIP_DIR}/core/tcp.c
    ${LWIP_DIR}/core/tcp_in.c
    ${LWIP_DIR}/core/tcp_out.c
    ${LWIP_DIR}/core/ipv4/ip4.c
    ${LWIP_DIR}/core/ipv4/ip4_addr.c
)

target_include_directories(tunstack PRIVATE
    ${CMAKE_CURRENT_SOURCE_DIR}
    ${CMAKE_CURRENT_SOURCE_DIR}/arch
    ${LWIP_DIR}/include
)

target_compile_definitions(tunstack PRIVATE _GNU_SOURCE)

find_library(log-lib log)
target_link_libraries(tunstack ${log-lib})
