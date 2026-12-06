#include <arpa/inet.h>
#include <resolv.h>
#include <stdio.h>
#include <string.h>

int main(void)
{
    struct __res_state state;
    memset(&state, 0, sizeof(state));
    if (res_ninit(&state) != 0) return 1;
    union res_sockaddr_union input[2] = {0};
    input[0].sin.sin_family = AF_INET;
    input[0].sin.sin_len = sizeof(input[0].sin);
    input[0].sin.sin_port = htons(5353);
    input[0].sin.sin_addr.s_addr = htonl(0x7F000001);
    input[1].sin6.sin6_family = AF_INET6;
    input[1].sin6.sin6_len = sizeof(input[1].sin6);
    input[1].sin6.sin6_port = htons(53);
    input[1].sin6.sin6_addr = in6addr_loopback;
    res_setservers(&state, input, 2);
    union res_sockaddr_union result[2];
    memset(result, 0, sizeof(result));
    const int reportedCount = res_getservers(&state, result, 1);
    const int bounded = result[1].sin.sin_family == 0;
    const int fullCount = res_getservers(&state, result, 2);
    const int matches = reportedCount == 2 && fullCount == 2 && bounded &&
        result[0].sin.sin_addr.s_addr == input[0].sin.sin_addr.s_addr &&
        result[0].sin.sin_port == input[0].sin.sin_port &&
        result[1].sin6.sin6_family == AF_INET6 &&
        memcmp(&result[1].sin6.sin6_addr, &input[1].sin6.sin6_addr, sizeof(struct in6_addr)) == 0;
    res_ndestroy(&state);
    printf("OPENMAC_PROVIDER_TEST Resolver %s\n", matches ? "PASS" : "FAIL");
    return matches ? 0 : 1;
}
