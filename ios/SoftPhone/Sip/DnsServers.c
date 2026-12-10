#include "DnsServers.h"

#include <arpa/inet.h>
#include <netinet/in.h>
#include <resolv.h>
#include <stdio.h>
#include <string.h>

int soft_phone_dns_servers(char* out, unsigned long capacity) {
    if (capacity == 0) return 0;
    out[0] = '\0';
    struct __res_state state;
    memset(&state, 0, sizeof state);
    if (res_ninit(&state) != 0) return 0;
    union res_sockaddr_union servers[8];
    const int found = res_getservers(&state, servers, 8);
    int count = 0;
    unsigned long used = 0;
    for (int i = 0; i < found; i++) {
        if (servers[i].sin.sin_family != AF_INET) continue;
        char text[INET_ADDRSTRLEN];
        if (!inet_ntop(AF_INET, &servers[i].sin.sin_addr, text, sizeof text)) continue;
        const int n = snprintf(out + used, capacity - used, "nameserver %s\n", text);
        if (n < 0 || (unsigned long)n >= capacity - used) break;
        used += (unsigned long)n;
        count++;
    }
    res_ndestroy(&state);
    return count;
}
