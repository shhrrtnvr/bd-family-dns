# Plan

## What we are doing

Parents in Bangladesh want to keep adult and betting sites away from their
children, and many pay for hardware and add-ons they don't need because
setup looks hard. We make the free way as easy as plugging in a router, and we
are honest about what any filter can and cannot do.

## Done (12 Dec)

1. The resolver: AdGuard Home with HaGeZi adult, gambling, ads, scam and
   bypass lists, plus our Bangladesh betting list. SafeSearch and YouTube
   Restricted Mode are forced. No query log is kept.
2. The resolver passes the user's area to Google and Quad9 (EDNS Client
   Subnet), so YouTube and Facebook still stream from the caches inside
   Bangladeshi ISPs and don't slow down.
3. The rate limit is per IP and generous, because many homes share one ISP
   address (CGNAT). ANY queries are refused, which stops most DNS
   amplification abuse.
4. Encrypted DNS: DNS-over-TLS (Android Private DNS) and DNS-over-HTTPS
   (iPhone) on dns.<domain>, with one wildcard certificate from Caddy.
5. The "Am I protected?" check: check.<domain> exists only inside our
   resolver, so a phone can load it only if its DNS goes through us.
6. The Bangladesh betting list: 30 brand patterns that catch every mirror
   (babu88q, krikya11, 1xbet-bangladesh...) plus exact domains. It blocks 475
   sites in the top 1 million that HaGeZi's gambling list misses. A GitHub
   check lists each pattern's matches so reviewers catch wrong blocks.
7. The website in Bangla: home with the check, Android, iPhone, router guide
   for five brands with the IPv6 and second-DNS steps, the ISP phone script,
   and the "what it can and cannot do" page.
8. The iPhone profile, signed with the server certificate so iOS shows it as
   verified.
9. A computer page: the "secure DNS" setting in Chrome, Edge and Firefox
   (works on any Wi-Fi, no new browser needed), Windows 11 encrypted DNS,
   the iPhone profile on Mac, and uBlock Origin for ads.
10. All of it runs locally and passes the 27-point test in server/test.sh.
   The website was checked on a phone-sized browser, protected and not.

## Done since

1. Live on family.<domain> and dns.<domain> on a free Oracle Cloud server in
   Singapore; the 27 checks pass from outside.
2. Public GitHub repo; the server reads the Bangladesh list from it.
3. Every commit is tested by GitHub Actions and deployed by the server
   itself, with rollback (docs/SERVER.md).

## Next

1. Use it on our own phones for a week; note anything that breaks.
2. Measure real speed from Dhaka on Grameenphone, Robi and one broadband line.
3. Some home networks answer every plain DNS lookup themselves (port 53),
   whatever server is set. On those, router setup does nothing; encrypted
   DNS (Android Private DNS, the iPhone profile, browser secure DNS) still
   works. Find out how common this is before promising router setup.
4. Check every router guide on a real router and replace each "ছবি" box
   with a real screenshot. Mark a router as checked only after that.
5. Check the Android and iPhone pages on real phones, including a Samsung,
   a Xiaomi and an iPhone.
6. Ask a Bangla speaker to read every page once for wording.
7. Watch five non-technical parents set it up on their own phone and router
   without help. Fix wherever they stop.
8. Only then: the 60-second reel, school teachers and imams, and the
   Bangladeshi tech groups.
9. Send the new betting domains to HaGeZi so every resolver gets them.
10. Once there are users, pitch one ISP on offering it as an opt-in family mode.

## Not building

1. Our own browser: the secure-DNS setting in the browser people already
   use does the blocking.
2. A curated kids' video app: content moderation is a full-time job.
   YouTube Restricted Mode is forced, and we point to YouTube Kids and
   Family Link.
3. A VPN: costly, and not what parents need.

## Open questions

1. A form to report a missed or wrongly blocked site for people without
   GitHub (a Google Form is enough at first).
2. Whether the bypass list (VPN and proxy sites) blocks anything parents
   need, such as office VPNs. If it does, we drop it.
3. Whether YouTube Restricted Mode should be moderate (now) or strict.
4. A second server for when the first is down. AdGuard Family as the second
   DNS covers this for routers, but not for phones set to dns.<domain>.
