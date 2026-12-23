#include <net/if.h>
#include <linux/netfilter/xt_CONNMARK.h>
#include <linux/netfilter/xt_DSCP.h>
#include <linux/netfilter/xt_MARK.h>
#include <linux/netfilter/xt_RATEEST.h>
#include <linux/netfilter/xt_TCPMSS.h>
#include <linux/netfilter_ipv4/ipt_ECN.h>
#include <linux/netfilter_ipv4/ipt_TTL.h>
#include <linux/netfilter_ipv6/ip6t_HL.h>

// These two target headers only wrap the lowercase headers. Their guards
// distinguish them even if a case-insensitive lookup finds the wrong file.
#if !defined(_XT_CONNMARK_H_target) || !defined(_XT_MARK_H_target)
#error "Expected the upper-case CONNMARK and MARK target headers"
#endif

static_assert(sizeof(xt_DSCP_info) > 0);
static_assert(sizeof(xt_rateest_target_info) > 0);
static_assert(sizeof(xt_tcpmss_info) > 0);
static_assert(sizeof(ipt_ECN_info) > 0);
static_assert(sizeof(ipt_TTL_info) > 0);
static_assert(sizeof(ip6t_HL_info) > 0);
