#ifndef DNS_SERVERS_H
#define DNS_SERVERS_H

/* The IPv4 DNS servers the phone is using, as "nameserver a.b.c.d\n" lines in `out`.
 * Returns how many were found (0: none). iOS has no /etc/resolv.conf for the SIP library
 * to read, so the app writes one from this. */
int soft_phone_dns_servers(char* out, unsigned long capacity);

#endif
