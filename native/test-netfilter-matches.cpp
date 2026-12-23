#include <net/if.h>
#include <linux/netfilter/xt_connmark.h>
#include <linux/netfilter/xt_dscp.h>
#include <linux/netfilter/xt_mark.h>
#include <linux/netfilter/xt_rateest.h>
#include <linux/netfilter/xt_tcpmss.h>
#include <linux/netfilter_ipv4/ipt_ecn.h>
#include <linux/netfilter_ipv4/ipt_ttl.h>
#include <linux/netfilter_ipv6/ip6t_hl.h>
#include <vector>

#if defined(_XT_CONNMARK_H_target) || defined(_XT_MARK_H_target)
#error "Expected the lowercase connmark and mark match headers"
#endif

static_assert(sizeof(xt_connmark_mtinfo1) > 0);
static_assert(sizeof(xt_dscp_info) > 0);
static_assert(sizeof(xt_mark_mtinfo1) > 0);
static_assert(sizeof(xt_rateest_match_info) > 0);
static_assert(sizeof(xt_tcpmss_match_info) > 0);
static_assert(sizeof(ipt_ecn_info) > 0);
static_assert(sizeof(ipt_ttl_info) > 0);
static_assert(sizeof(ip6t_hl_info) > 0);

int main() { return std::vector<int>().size(); }
